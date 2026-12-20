//! authlab — labo PC pour valider la connexion Apple ID et l'installation USB
//! avec le meme moteur qu'iloader (isideload 0.6.4 + idevice).
//!
//! Securite : l'Apple ID et le mot de passe sont lus dans `.env` (ignore par git)
//! et ne sont JAMAIS affiches. Le code 2FA est saisi dans une fenetre locale ou
//! dans `2fa.txt`, et n'est jamais journalise.

use std::{
    env,
    path::{Path, PathBuf},
    process::Command,
    time::{Duration, Instant},
};

use idevice::usbmuxd::{Connection, UsbmuxdAddr, UsbmuxdConnection};
use isideload::{
    anisette::remote_v3::{DEFAULT_ANISETTE_V3_URL, RemoteV3AnisetteProvider},
    auth::apple_account::{AppleAccount, TwoFactorCallbackParams, TwoFactorCallbackResponse},
    dev::{developer_session::DeveloperSession, teams::TeamsApi},
    sideload::{
        SideloaderBuilder,
        builder::{
            ExtensionsBehavior, ExtensionsBehaviorSelection, MaxCertsBehavior, TeamSelection,
        },
    },
    util::{
        callbacks::{ExtensionsBehaviorCallbackBox, MaxCertsCallbackBox},
        keyring_storage::KeyringStorage,
    },
};
use rootcause::Report;
use tracing::Level;
use tracing_subscriber::FmtSubscriber;

/// Etat anisette propre a authlab (provisioning independant de celui d'iloader).
const ANISETTE_STORAGE_SERVICE: &str = "persostore-authlab";
/// Pour la signature, on reutilise le stockage d'iloader (meme cle privee + certificat
/// deja emis pour ce compte) afin de ne pas demander un nouveau certificat a Apple.
const SIDELOAD_STORAGE_SERVICE: &str = "iloader";
const SIDELOAD_MACHINE_NAME: &str = "iloader";

#[tokio::main]
async fn main() {
    rustls::crypto::ring::default_provider()
        .install_default()
        .expect("rustls provider");

    if let Err(e) = isideload::init() {
        eprintln!("init isideload: {e:?}");
    }

    let subscriber = FmtSubscriber::builder()
        .with_max_level(Level::INFO)
        .finish();
    let _ = tracing::subscriber::set_global_default(subscriber);

    let args: Vec<String> = env::args().skip(1).collect();
    let result = match args.first().map(String::as_str) {
        Some("login") => cmd_login().await,
        Some("install") => match args.get(1) {
            Some(path) => cmd_install(PathBuf::from(path)).await,
            None => Err("usage : authlab install <chemin\\vers\\app.ipa>".to_string()),
        },
        _ => {
            print_usage();
            return;
        }
    };

    if let Err(message) = result {
        eprintln!("\nECHEC : {message}");
        std::process::exit(1);
    }
}

fn print_usage() {
    println!("authlab — labo PC (isideload 0.6.4)");
    println!();
    println!("  authlab login              Valide le login Apple ID + 2FA et liste les equipes");
    println!("  authlab install <app.ipa>  Login puis signe et installe l'IPA sur l'iPhone en USB");
    println!();
    println!("Les identifiants sont lus dans lab/authlab/.env (voir .env.example).");
}

fn err_dbg(e: impl std::fmt::Debug) -> String {
    format!("{e:?}")
}

fn load_env() {
    if dotenvy::dotenv().is_err() {
        let fallback = Path::new(env!("CARGO_MANIFEST_DIR")).join(".env");
        let _ = dotenvy::from_path(fallback);
    }
}

struct Credentials {
    apple_id: String,
    password: String,
    anisette_url: String,
}

fn credentials() -> Result<Credentials, String> {
    load_env();

    let apple_id = env::var("APPLE_ID")
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .ok_or_else(|| {
            "APPLE_ID manquant : cree lab/authlab/.env a partir de .env.example.".to_string()
        })?;

    let password = env::var("APPLE_PASSWORD")
        .map_err(|_| "APPLE_PASSWORD manquant dans lab/authlab/.env.".to_string())?;
    if password.is_empty() {
        return Err("APPLE_PASSWORD est vide dans lab/authlab/.env.".to_string());
    }

    let anisette_url = env::var("ANISETTE_SERVER")
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| DEFAULT_ANISETTE_V3_URL.to_string());

    Ok(Credentials {
        apple_id,
        password,
        anisette_url,
    })
}

fn mask_email(email: &str) -> String {
    if let Some((user, domain)) = email.split_once('@') {
        let chars: Vec<char> = user.chars().collect();
        if chars.len() >= 2 {
            return format!("{}***{}@{}", chars[0], chars[chars.len() - 1], domain);
        }
        return format!("***@{}", domain);
    }
    "***".to_string()
}

fn build_provider(url: &str) -> Result<RemoteV3AnisetteProvider, String> {
    RemoteV3AnisetteProvider::new(
        url,
        Box::new(KeyringStorage::new(ANISETTE_STORAGE_SERVICE.to_string())),
        "0".to_string(),
    )
    .map_err(err_dbg)
}

async fn apple_login(creds: &Credentials) -> Result<(AppleAccount, DeveloperSession), String> {
    println!(
        "== Connexion Apple ID {} via anisette {} ==",
        mask_email(&creds.apple_id),
        creds.anisette_url
    );
    let provider = build_provider(&creds.anisette_url)?;

    let callback = |params: TwoFactorCallbackParams| async move {
        Ok::<TwoFactorCallbackResponse, Report>(two_factor_prompt(params).await)
    };

    let mut account = AppleAccount::builder(&creds.apple_id)
        .anisette_provider(provider)
        .login(&creds.password, callback)
        .await
        .map_err(err_dbg)?;

    println!("Login Apple ID OK.");

    let dev = DeveloperSession::from_account(&mut account)
        .await
        .map_err(err_dbg)?;

    Ok((account, dev))
}

async fn cmd_login() -> Result<(), String> {
    let creds = credentials()?;
    let (_account, mut dev) = apple_login(&creds).await?;

    match dev.list_teams().await {
        Ok(teams) if !teams.is_empty() => {
            println!("Equipes de developpement detectees :");
            for (i, team) in teams.iter().enumerate() {
                println!(
                    "  {}. {} ({})",
                    i + 1,
                    team.name.as_deref().unwrap_or("<sans nom>"),
                    team.team_id
                );
            }
        }
        Ok(_) => println!("Aucune equipe retournee (compte sans equipe de developpement ?)."),
        Err(e) => println!("Login OK, mais liste des equipes indisponible : {}", err_dbg(e)),
    }

    println!("\nSUCCES : l'authentification Apple fonctionne depuis ce PC avec cette configuration.");
    Ok(())
}

async fn cmd_install(ipa_path: PathBuf) -> Result<(), String> {
    if !ipa_path.is_file() {
        return Err(format!("IPA introuvable : {}", ipa_path.display()));
    }

    let creds = credentials()?;
    let (_account, dev) = apple_login(&creds).await?;

    let mut usbmuxd = UsbmuxdConnection::default().await.map_err(err_dbg)?;
    let devices = usbmuxd.get_devices().await.map_err(err_dbg)?;
    if devices.is_empty() {
        return Err(
            "Aucun iPhone detecte en USB. Branche-le, deverrouille-le et accepte 'Faire confiance'."
                .to_string(),
        );
    }

    println!("Appareils detectes :");
    for (i, d) in devices.iter().enumerate() {
        println!("  {}. {} ({:?})", i + 1, d.udid, d.connection_type);
    }
    let device = devices
        .iter()
        .find(|d| matches!(d.connection_type, Connection::Usb))
        .unwrap_or(&devices[0]);

    let addr = UsbmuxdAddr::from_env_var().map_err(err_dbg)?;
    let provider = device.to_provider(addr, "authlab");

    let mut sideloader = SideloaderBuilder::<MaxCertsCallbackBox, ExtensionsBehaviorCallbackBox>::new(
        dev,
        creds.apple_id.clone(),
    )
    .team_selection(TeamSelection::First)
    .max_certs_behavior(MaxCertsBehavior::Error)
    .extensions_behavior(ExtensionsBehaviorSelection::Fixed(
        ExtensionsBehavior::ReuseMain,
    ))
    .storage(Box::new(KeyringStorage::new(SIDELOAD_STORAGE_SERVICE.to_string())))
    .machine_name(SIDELOAD_MACHINE_NAME.to_string())
    .build();

    println!("Signature et installation de {} ...", ipa_path.display());
    let result = sideloader
        .install_app(
            &provider,
            ipa_path,
            false,
            None::<fn(f32) -> std::future::Ready<()>>,
            None,
        )
        .await
        .map_err(err_dbg)?;

    println!("Installation terminee : {:?}", result);
    println!("\nSUCCES : IPA signe et installe sur l'iPhone.");
    Ok(())
}

async fn two_factor_prompt(params: TwoFactorCallbackParams) -> TwoFactorCallbackResponse {
    let mut prompt = String::new();
    if let Some(err) = &params.last_error {
        prompt.push_str(&format!("Derniere erreur Apple : {}\n\n", err));
    }
    if params.unknown {
        prompt.push_str("La methode precedente n'a pas abouti.\n");
    }
    if params.sms {
        let number = params
            .selected_number_id
            .and_then(|id| params.numbers.iter().find(|n| n.id == id))
            .map(|n| n.number_with_dial_code.clone())
            .unwrap_or_else(|| "ton numero".to_string());
        prompt.push_str(&format!("Apple a envoye un code par SMS au {}.\n", number));
    } else {
        prompt.push_str("Apple a envoye un code de verification sur tes appareils (iPhone).\n");
    }
    prompt.push_str("\nEntre le code a 6 chiffres.\n");
    prompt.push_str("Autres choix : \"r\" = renvoyer le code, \"d\" = envoyer sur mes appareils");
    if params.sms || params.unknown {
        prompt.push_str(", \"p<id>\" = choisir un autre numero");
    }
    prompt.push('.');
    if !params.numbers.is_empty() {
        prompt.push_str("\n\nNumeros disponibles :");
        for n in &params.numbers {
            prompt.push_str(&format!("\n  id {} : {}", n.id, n.number_with_dial_code));
        }
    }

    let input = ask_user_code("authlab - verification Apple", &prompt).await;
    let trimmed = input.trim();
    if trimmed.is_empty() {
        return TwoFactorCallbackResponse::Abort;
    }
    if trimmed.eq_ignore_ascii_case("d") {
        return TwoFactorCallbackResponse::SendToDevices;
    }
    if trimmed.eq_ignore_ascii_case("r") {
        return TwoFactorCallbackResponse::ResendCode;
    }
    if let Some(rest) = trimmed
        .strip_prefix('p')
        .or_else(|| trimmed.strip_prefix('P'))
    {
        if let Ok(id) = rest.trim().parse::<u32>() {
            return TwoFactorCallbackResponse::SendSms(id);
        }
    }
    TwoFactorCallbackResponse::SubmitCode(trimmed.to_string())
}

async fn ask_user_code(title: &str, prompt: &str) -> String {
    let use_file = env::var("AUTHLAB_2FA_FILE")
        .map(|v| v == "1")
        .unwrap_or(false);

    if !use_file {
        let title = title.to_string();
        let prompt = prompt.to_string();
        if let Ok(Some(code)) = tokio::task::spawn_blocking(move || popup_input(&title, &prompt)).await
        {
            // Some("") = l'utilisateur a annule -> abandon.
            return code;
        }
    }

    wait_code_file(prompt).await
}

fn popup_input(title: &str, prompt: &str) -> Option<String> {
    #[cfg(target_os = "windows")]
    {
        const SCRIPT: &str = "Add-Type -AssemblyName Microsoft.VisualBasic; $r = [Microsoft.VisualBasic.Interaction]::InputBox($env:AUTHLAB_PROMPT, $env:AUTHLAB_TITLE); [Console]::Out.Write($r)";
        let output = Command::new("powershell.exe")
            .args(["-NoProfile", "-STA", "-Command", SCRIPT])
            .env("AUTHLAB_PROMPT", prompt)
            .env("AUTHLAB_TITLE", title)
            .output()
            .ok()?;
        if !output.status.success() {
            return None;
        }
        return Some(String::from_utf8_lossy(&output.stdout).trim().to_string());
    }

    #[cfg(not(target_os = "windows"))]
    {
        let _ = (title, prompt);
        None
    }
}

async fn wait_code_file(prompt: &str) -> String {
    let path = env::var("AUTHLAB_2FA_FILE_PATH")
        .map(PathBuf::from)
        .unwrap_or_else(|_| Path::new(env!("CARGO_MANIFEST_DIR")).join("2fa.txt"));

    println!("\n{prompt}\n");
    println!(
        "Fenetre de saisie indisponible : ecris le code 2FA dans le fichier\n  {}\n(attente jusqu'a 5 minutes...)",
        path.display()
    );

    let start = Instant::now();
    loop {
        if let Ok(content) = tokio::fs::read_to_string(&path).await {
            let code = content.trim().to_string();
            if !code.is_empty() {
                let _ = tokio::fs::remove_file(&path).await;
                return code;
            }
        }
        if start.elapsed() > Duration::from_secs(300) {
            println!("Delai depasse pour le code 2FA.");
            return String::new();
        }
        tokio::time::sleep(Duration::from_millis(700)).await;
    }
}
