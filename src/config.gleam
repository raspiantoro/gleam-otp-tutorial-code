import gleam/erlang/process
import tracker/agent.{type AgentFactoryName}
import tracker/registry.{type Message as RegistryMessage}

pub type Config {
  Config(web_port: Int, tracker: TrackerConfig)
}

pub type TrackerConfig {
  TrackerConfig(
    registry_name: process.Name(RegistryMessage),
    agent_factory_name: AgentFactoryName,
  )
}
