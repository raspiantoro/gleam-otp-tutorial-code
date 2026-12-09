import disk/storage.{type Message as StorageMessage}
import gleam/erlang/process
import tracker/agent.{type AgentFactoryName}
import tracker/catalog.{type Catalog}
import tracker/registry.{type Message as RegistryMessage}

pub type Config {
  Config(web_port: Int, tracker: TrackerConfig, storage: StorageConfig)
}

pub type TrackerConfig {
  TrackerConfig(
    registry_name: process.Name(RegistryMessage),
    agent_factory_name: AgentFactoryName,
  )
}

pub type StorageConfig {
  StorageConfig(
    process_name: process.Name(StorageMessage(Catalog)),
    spec: storage.Spec(Catalog),
  )
}
