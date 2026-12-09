import constants
import gleam/dynamic/decode.{type Decoder}
import gleam/erlang/process.{type Subject}
import gleam/io
import gleam/json.{type Json}
import gleam/otp/actor
import gleam/otp/supervision.{type ChildSpecification}
import gleam/result
import gleam/string
import storail.{type Collection}

type State(value) {
  State(
    path: String,
    filename: String,
    default_value: fn() -> value,
    codec: Codec(value),
  )
}

pub type Codec(value) {
  Codec(to_json: fn(value) -> Json, decoder: fn() -> Decoder(value))
}

pub opaque type Message(value) {
  Get(String, Subject(value))
  Write(String, value)
}

pub type Spec(value) {
  Spec(
    storage_path: String,
    filename: String,
    default_value: fn() -> value,
    codec: Codec(value),
  )
}

pub fn supervised(
  spec spec: Spec(value),
  name name: process.Name(Message(value)),
) -> ChildSpecification(Subject(Message(value))) {
  let start_actor = fn() {
    actor.new(State(
      path: spec.storage_path,
      filename: spec.filename,
      default_value: spec.default_value,
      codec: spec.codec,
    ))
    |> actor.on_message(handle_message)
    |> actor.named(name)
    |> actor.start
  }

  supervision.worker(start_actor)
}

pub fn get(subject: Subject(Message(data)), name: String) -> data {
  actor.call(subject, constants.timeout, Get(name, _))
}

pub fn write(subject: Subject(Message(data)), data: data, name: String) {
  actor.send(subject, Write(name, data))
}

fn handle_message(
  state: State(data),
  message: Message(data),
) -> actor.Next(State(data), Message(data)) {
  case message {
    Get(tracker_name, reply_to) -> {
      let collection = collection(state, tracker_name)
      let key = storail.key(collection, state.filename)
      let data = storail.read(key) |> result.unwrap(state.default_value())

      actor.send(reply_to, data)
      actor.continue(state)
    }
    Write(tracker_name, catalog) -> {
      let collection = collection(state, tracker_name)
      let key = storail.key(collection, state.filename)

      let _ =
        storail.write(key, catalog)
        |> result.map_error(fn(error) {
          io.println("storage error: " <> string.inspect(error))
          error
        })

      actor.continue(state)
    }
  }
}

fn collection(state: State(data), tracker_name: String) -> Collection(data) {
  let cfg = storail.Config(state.path)

  storail.Collection(
    name: tracker_name,
    to_json: state.codec.to_json,
    decoder: state.codec.decoder(),
    config: cfg,
  )
}
