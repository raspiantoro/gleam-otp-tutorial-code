import constants
import disk/storage
import gleam/dict
import gleam/erlang/process.{type Subject}
import gleam/io
import gleam/otp/actor
import gleam/time/calendar
import tracker/catalog.{type Catalog}
import tracker/expense.{type CreateExpense, type Expense, type Summary}

import gleam/otp/factory_supervisor.{type Message as FactoryMessage}

pub type AgentFactoryName =
  process.Name(FactoryMessage(String, AgentSubject))

pub type AgentSubject =
  Subject(Message)

pub opaque type Message {
  Add(CreateExpense, Subject(Expense))
  GetAll(Subject(List(Expense)))
  MonthlyDetail(
    month: calendar.Month,
    year: Int,
    reply_to: Subject(List(Expense)),
  )
  MonthlySummary(month: calendar.Month, year: Int, reply_to: Subject(Summary))
}

type State {
  State(
    name: String,
    storage_name: process.Name(storage.Message(Catalog)),
    catalog: Catalog,
  )
}

pub fn start(
  storage_name: process.Name(storage.Message(Catalog)),
) -> fn(String) -> Result(actor.Started(Subject(Message)), actor.StartError) {
  fn(name) {
    io.println("Starting agent: " <> name)

    let catalog =
      process.named_subject(storage_name)
      |> storage.get(name)

    let state = State(name:, storage_name:, catalog:)

    actor.new(state)
    |> actor.on_message(handle_message)
    |> actor.start
  }
}

pub fn supervised(
  agent_factory_name: AgentFactoryName,
  storage_name: process.Name(storage.Message(Catalog)),
) {
  factory_supervisor.worker_child(start(storage_name))
  |> factory_supervisor.named(agent_factory_name)
  |> factory_supervisor.supervised
}

pub fn add_expense(
  agent: Subject(Message),
  create_expense: CreateExpense,
) -> Expense {
  actor.call(agent, constants.timeout, Add(create_expense, _))
}

pub fn get_all(agent: Subject(Message)) -> List(Expense) {
  actor.call(agent, constants.timeout, GetAll)
}

pub fn monthly_detail(
  agent: Subject(Message),
  month month: calendar.Month,
  year year: Int,
) -> List(Expense) {
  actor.call(agent, constants.timeout, MonthlyDetail(month, year, _))
}

pub fn monthly_summary(
  agent: Subject(Message),
  month month: calendar.Month,
  year year: Int,
) -> Summary {
  actor.call(agent, constants.timeout, MonthlySummary(month, year, _))
}

fn handle_message(
  state: State,
  message: Message,
) -> actor.Next(State, Message) {
  case message {
    Add(create_expense, reply_to) -> {
      let #(new_expense, new_catalog) =
        catalog.add_expense(state.catalog, create_expense)

      actor.send(reply_to, new_expense)

      process.named_subject(state.storage_name)
      |> storage.write(new_catalog, state.name)

      actor.continue(State(..state, catalog: new_catalog))
    }

    GetAll(reply_to) -> {
      process.send(reply_to, catalog.all(state.catalog) |> dict.values)
      actor.continue(state)
    }

    MonthlyDetail(month:, year:, reply_to:) -> {
      process.send(
        reply_to,
        catalog.monthly_detail(state.catalog, month:, year:) |> dict.values,
      )
      actor.continue(state)
    }

    MonthlySummary(month:, year:, reply_to:) -> {
      process.send(
        reply_to,
        catalog.monthly_summary(state.catalog, month:, year:),
      )
      actor.continue(state)
    }
  }
}
