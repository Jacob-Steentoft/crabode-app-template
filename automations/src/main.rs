use crabode::mqtt::entities::Entities;
use crabode::prelude::*;
use crabode::runtime::MqttPolicy;
use serde::Deserialize;

const NODE: &str = "automations";

fn notification(message: &str) -> ServiceCall {
    ServiceCall::new("persistent_notification", "create")
        .field("notification_id", NODE)
        .field("title", "Automations")
        .field("message", message)
}

async fn started(ha: Ha) -> AutomationResult {
    ha.call(&notification("The automations are running."))
        .await?;
    Ok(())
}

async fn hello_button(ha: Ha) -> AutomationResult {
    let button = ha
        .mqtt()?
        .button("say_hello")
        .name("Say hello")
        .declare()
        .await?;
    let presses = button.commands();
    while presses.next().await.is_some() {
        ha.call(&notification("Hello!")).await?;
    }
    Ok(())
}

/// The app's options, which the Supervisor writes from the app's Configuration tab.
const APP_OPTIONS: &str = "/data/options.json";

#[derive(Deserialize)]
struct AppOptions {
    live_automations: Vec<String>,
}

fn live_automations() -> Result<Vec<String>, BoxError> {
    match std::fs::read_to_string(APP_OPTIONS) {
        Ok(text) => Ok(serde_json::from_str::<AppOptions>(&text)?.live_automations),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
            Ok(std::env::var("LIVE_AUTOMATIONS")
                .unwrap_or_default()
                .split(',')
                .map(str::trim)
                .filter(|name| !name.is_empty())
                .map(String::from)
                .collect())
        }
        Err(error) => Err(error.into()),
    }
}

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt::init();
    if let Err(error) = run().await {
        eprintln!("error: {error}");
        std::process::exit(1);
    }
}

async fn run() -> Result<(), BoxError> {
    Runtime::builder()
        .connect_from_env()?
        .mqtt_from_env(Entities::builder(NODE), NODE)
        .mqtt_policy(MqttPolicy::Optional)
        .automation("started", started)
        .automation("hello_button", hello_button)
        .dry_run_except(live_automations()?)
        .build()?
        .run()
        .await?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use crabode::testkit::Scenario;

    use super::*;

    const SAY_HELLO: &str = "automations/say_hello/press";

    #[tokio::test(start_paused = true)]
    async fn a_start_is_announced() {
        let run = Scenario::new().automation("started", started).start().await;
        run.expect_call(&notification("The automations are running."));
        run.finish().await;
    }

    #[tokio::test(start_paused = true)]
    async fn each_press_says_hello() {
        let run = Scenario::new()
            .with_mqtt(NODE)
            .automation("hello_button", hello_button)
            .start()
            .await;
        assert!(run.mqtt().discovered("button", "say_hello").is_some());

        run.mqtt().publish(SAY_HELLO, "PRESS").await;
        run.expect_call(&notification("Hello!"));
        run.mqtt().publish(SAY_HELLO, "PRESS").await;
        run.expect_call(&notification("Hello!"));
        run.finish().await;
    }
}
