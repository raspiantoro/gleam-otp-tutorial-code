import config.{type Config}
import gleam/io
import gleam/otp/static_supervisor.{type Supervisor, OneForAll}
import gleam/otp/supervision.{type ChildSpecification}
import tracker/registry

import tracker/agent

pub fn supervised(config: Config) -> ChildSpecification(Supervisor) {
  io.println("Starting tracker supervision tree")

  static_supervisor.new(OneForAll)
  |> static_supervisor.add(agent.supervised(
    config.tracker.agent_factory_name,
    config.storage.process_name,
  ))
  |> static_supervisor.add(
    supervision.worker(registry.start(
      config.tracker.registry_name,
      config.tracker.agent_factory_name,
    )),
  )
  |> static_supervisor.supervised
}
