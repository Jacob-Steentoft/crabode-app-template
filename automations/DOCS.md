# Automations

This app runs automations written in Rust with
[crabode](https://github.com/Jacob-Steentoft/crabode). It connects to Home Assistant through the
Supervisor, so it needs no address or token.

## Dry run and live

Every automation starts in dry run: it reads the states and decides, but a service call is only
written to the Log tab, as `dry run: service call not sent`, with the service, the target and the
data. When that is what you want, add the automation's name to **Live automations** in the
Configuration tab and restart the app.

The automations of this app:

| Name | What it does |
|---|---|
| `started` | Shows a notification when the app has started. |
| `hello_button` | Adds a "Say hello" button. Each press shows a notification. |

## MQTT

Entities of the app's own, such as the "Say hello" button, come over MQTT. They need the
Mosquitto broker app and Home Assistant's MQTT integration. The app finds the broker by itself.
Without a broker, the automations that need one wait for it, and the others run.
