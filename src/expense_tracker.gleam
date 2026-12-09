import config.{type Config, Config, TrackerConfig}
import disk/storage.{Codec}
import envoy
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/otp/actor
import gleam/otp/static_supervisor.{type Supervisor}
import gleam/result
import tracker/catalog
import tracker/codec
import tracker/supervisor as tracker_supervisor
import web

fn start_supervision_tree(config: Config) -> actor.StartResult(Supervisor) {
  io.println("Starting supervision tree")

  static_supervisor.new(static_supervisor.OneForOne)
  |> static_supervisor.add(tracker_supervisor.supervised(config))
  |> static_supervisor.add(web.supervised(config))
  |> static_supervisor.add(storage.supervised(
    spec: config.storage.spec,
    name: config.storage.process_name,
  ))
  |> static_supervisor.start
}

pub fn start() {
  let assert Ok(web_port) =
    envoy.get("WEB_PORT")
    |> result.unwrap("8080")
    |> int.parse
    as "WEB_PORT must be a valid integer"

  let storage_path =
    envoy.get("STORAGE_PATH")
    |> result.unwrap(".")

  let config =
    Config(
      web_port:,
      tracker: TrackerConfig(
        registry_name: process.new_name("registry_actor"),
        agent_factory_name: process.new_name("agent_factory"),
      ),
      storage: config.StorageConfig(
        process_name: process.new_name("storage_actor"),
        spec: storage.Spec(
          storage_path:,
          filename: "expenses",
          default_value: catalog.new,
          codec: Codec(
            to_json: codec.catalog_to_json,
            decoder: codec.catalog_decoder,
          ),
        ),
      ),
    )

  let assert Ok(_) = start_supervision_tree(config)
    as "failed to start supervision tree"

  Nil
}

pub fn main() -> Nil {
  start()
  process.sleep_forever()
}
