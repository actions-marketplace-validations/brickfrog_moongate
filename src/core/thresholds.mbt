///|
/// Is there any legal pair of cutoffs that satisfies all recorded runs?
/// Each required decisive run bounds both cutoffs from above. Their component-
/// wise minima are therefore the strictest pair that could accept every one.
/// If this pair still accepts a required review, every looser pair will too.
struct ThresholdEvidence {
  mut count : Int32
  mut limits : Thresholds
  mut conflict : String?
  reviews : Array[(String, ChoiceAnswer)]
}

///|
pub fn ThresholdEvidence::new() -> ThresholdEvidence {
  {
    count: 0,
    limits: { min_probability: 1.0, min_confidence: 1.0, },
    conflict: None,
    reviews: [],
  }
}

///|
pub fn ThresholdEvidence::add(
  self : ThresholdEvidence,
  case_id : String,
  run_number : Int32,
  expected : Decision,
  answer : ChoiceAnswer,
) -> Unit {
  self.count += 1
  if self.conflict is Some(_) {
    return
  }
  let location = "Case '\{sanitize_line(case_id)}' run \{run_number}"
  if expected == DecideReview {
    if answer.choice != label_insufficient {
      self.reviews.push((location, answer))
    }
    return
  }
  let probability = answer.probability_of(answer.choice)
  if answer.choice != expected.label() {
    self.conflict = Some(
      "\{location} chose \{answer.choice} where \{expected.label()} was required.",
    )
  } else if probability <= 0.5 {
    self.conflict = Some(
      "\{location} needed a decisive answer at probability \{probability}. The cutoff must exceed 0.5.",
    )
  } else {
    self.limits = {
      min_probability: Double::min(self.limits.min_probability, probability),
      min_confidence: Double::min(self.limits.min_confidence, answer.confidence),
    }
  }
}

///|
pub fn ThresholdEvidence::conflict(self : ThresholdEvidence) -> String? {
  if self.conflict is Some(_) {
    return self.conflict
  }
  for (location, answer) in self.reviews {
    if decide_at(self.limits, answer) != DecideReview {
      return Some(
        "\{location} requires review but clears even the strictest cutoffs that preserve all required decisions.",
      )
    }
  }
  None
}

///|
pub fn ThresholdEvidence::strictest(self : ThresholdEvidence) -> Thresholds? {
  if self.count == 0 || self.conflict() is Some(_) {
    None
  } else {
    Some(self.limits)
  }
}

///|
pub impl ToJson for ThresholdEvidence with fn to_json(self) {
  if self.count == 0 {
    return Json::null()
  }
  if self.conflict() is Some(reason) {
    Json::object({ "feasible": false, "conflict": Json(reason) })
  } else {
    Json::object({
      "feasible": true,
      "max_min_probability": Json(self.limits.min_probability),
      "max_min_confidence": Json(self.limits.min_confidence),
    })
  }
}
