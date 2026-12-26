///|
/// Planning is a diagnostic. Any selected rule that cannot form a request
/// makes the plan incomplete, even if the rule is advisory during a check.
pub fn Plan::exit_code(self : Plan) -> Int32 {
  if !self.errors.is_empty() ||
    self.items.any(fn(item) { item.route is Unavailable(_) }) {
    2
  } else {
    0
  }
}

///|
fn Route::label(self : Route) -> String {
  match self {
    Skip => "not_applicable"
    Unavailable(_) => "error"
    Ready(_) => "ready"
  }
}

///|
fn json_ref(value : String?) -> Json {
  match value {
    Some(oid) => Json::string(oid)
    None => Json::null()
  }
}

///|
/// The default output describes the scope. Only an explicit local export
/// includes code. The body string is the exact UTF-8 JSON sent by check.
pub fn Plan::render_json(
  self : Plan,
  include_requests~ : Bool = false,
) -> String {
  let rules : Array[Json] = []
  for item in self.items {
    let rule = item.rule
    rules.push(
      Json::object({
        "id": Json::string(rule.id),
        "severity": Json::string(rule.severity.label()),
        "status": Json::string(item.route.label()),
        "paths": Json(item.paths),
        "context": if item.route is Skip {
          Json::array([])
        } else {
          Json(rule.context)
        },
        "batch": match item.route {
          Ready(index) => Json(index + 1)
          _ => Json::null()
        },
        "detail": match item.route {
          Unavailable(detail) => Json::string(detail)
          _ => Json::null()
        },
      }),
    )
  }
  let requests : Array[Json] = []
  for index, batch in self.batches {
    let summary : Map[String, Json] = {
      "batch": Json(index + 1),
      "rules": Json(batch.ids),
      "bytes": Json(batch.bytes),
      "sha256": Json(batch.digest()),
    }
    if include_requests {
      summary["body"] = Json::string(batch.body)
    }
    requests.push(Json::object(summary))
  }
  Json::object({
    "schema_version": 1,
    "kind": "plan",
    "base": json_ref(self.base),
    "head": json_ref(self.head),
    "merge_base": json_ref(self.merge_base),
    "config_ref": json_ref(self.config_ref),
    "requested_model": Json(self.model),
    "max_request_bytes": Json(max_request_bytes),
    "rules": Json::array(rules),
    "unmatched_paths": Json(self.unmatched),
    "requests": Json::array(requests),
    "errors": Json(self.errors),
    "exit_code": Json(self.exit_code()),
  }).stringify() +
  "\n"
}

///|
pub fn Plan::render_text(self : Plan) -> String {
  let out = StringBuilder()
  out.write_string("Offline plan for \{@core.sanitize_line(self.model)}\n")
  for item in self.items {
    out.write_string(
      "\{item.rule.id} (\{item.rule.severity.label()}): \{item.route.label()}",
    )
    match item.route {
      Ready(index) => out.write_string(" in batch \{index + 1}")
      Unavailable(detail) =>
        out.write_string(" — \{@core.sanitize_line(detail)}")
      Skip => ()
    }
    out.write_string("\n")
    for path in item.paths {
      out.write_string("  patch    \{@core.sanitize_line(path)}\n")
    }
    if !(item.route is Skip) {
      for path in item.rule.context {
        out.write_string("  context  \{@core.sanitize_line(path)}\n")
      }
    }
  }
  for path in self.unmatched {
    out.write_string("unmatched  \{@core.sanitize_line(path)}\n")
  }
  for index, batch in self.batches {
    out.write_string(
      "batch \{index + 1}: \{batch.bytes}/\{max_request_bytes} bytes (\{batch.ids.join(", ")})\n",
    )
  }
  for err in self.errors {
    out.write_string("ERROR: \{@core.sanitize_line(err)}\n")
  }
  out.write_string(
    "Planned requests: \{self.batches.length()}. No API calls.\n",
  )
  out.to_string()
}
