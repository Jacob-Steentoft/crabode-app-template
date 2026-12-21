# crabode app template

Your own Home Assistant automations, written in Rust with
[crabode](https://github.com/Jacob-Steentoft/crabode) and installed as a Home Assistant app (add-on).
Copy this repository, write your automations, push, and install the app from your copy.

The example app has two automations: one shows a notification when the app starts, and one adds a
"Say hello" button over MQTT. Each automation starts in dry run, which only logs what it would do.

## Make it yours

1. **Copy it:** "Use this template" at the top of this page, then clone your copy.
2. **Point it at your copy.** In `repository.yaml`, set `name`, `url` and `maintainer`. In
   `automations/config.yaml`, set `url`, and set `image` to
   `ghcr.io/<your GitHub name, in lower case>/crabode-automations`.
3. **Write your automations** in `automations/src/main.rs`, and test them with `cargo test` in
   `automations/`. The tests need no Home Assistant.
4. **Type them with your own home:** generate Rust for your entities and services with
   `crabode-codegen`, as in the crabode book's
   [Generating your home](https://jacob-steentoft.github.io/crabode/getting-started/generating-your-home.html),
   with `--out-dir automations/src/generated`, and add `mod generated;` to `main.rs`. Then
   a call to an entity or a field your home does not have does not compile. Your generated code
   names your entities, so keep that in mind before you share your copy.
5. **Publish:** raise `version` in `automations/config.yaml`, say what changed in
   `automations/CHANGELOG.md`, and push to `main`. The Builder workflow builds the image for amd64
   and aarch64 and publishes it on ghcr.io. The first time, make the package public: on GitHub,
   your profile, Packages, `crabode-automations`, Package settings, Change visibility.

## Install it

1. In Home Assistant, open the app store, and add your copy's address under Repositories in
   its menu at the top right.
2. Install **Automations** and start it. Its Log tab shows what each automation would do.
3. To let an automation act for real, add its name to **Live automations** in the app's
   Configuration tab, and restart the app.

Entities of the app's own, such as the button, need the Mosquitto broker app and Home Assistant's
MQTT integration. The app finds the broker through the Supervisor.

## The checks

| Workflow | What it does |
|---|---|
| Rust | `cargo fmt`, `cargo clippy` and `cargo test` |
| Lint | Home Assistant's app linter on `automations/` |
| Builder | Builds the image for both architectures; on `main`, publishes a new `version` |
| Supervisor | Installs the app under a real Supervisor in Home Assistant's app devcontainer, with the Mosquitto broker app, and checks its log: the dry run, then live, then a stop. |

## Layout

| Path | What it is |
|---|---|
| `repository.yaml` | Makes the repository an app repository for Home Assistant. |
| `automations/config.yaml` | The app: its name, version, architectures, image and options. |
| `automations/Dockerfile` | Builds the program, and a small image to run it in. |
| `automations/src/main.rs` | The automations, and their tests. |
| `automations/DOCS.md` | The app's documentation, shown in Home Assistant. |

## Licence

[MIT-0](LICENSE): an app made from this template need not keep its notice. The crabode crates it
depends on are [MIT](https://github.com/Jacob-Steentoft/crabode/blob/main/LICENSE).
