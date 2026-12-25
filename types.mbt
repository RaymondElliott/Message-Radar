///|
/// One feed entry after parsing, before scoring.
pub(all) struct Item {
  title : String
  link : String
  summary : String
  source : String
  weight : Int32
  published : Int64 // epoch seconds, 0 = unknown
}

///|
/// A configured feed source.
pub(all) struct Source {
  name : String
  url : String
  weight : Int32
}

///|
/// Five-dimension score, each dimension 0..20, total 0..100.
pub(all) struct Score {
  relevance : Int32
  authority : Int32
  novelty : Int32
  actionability : Int32
  timeliness : Int32
}

///|
pub fn Score::total(self : Score) -> Int32 {
  self.relevance +
  self.authority +
  self.novelty +
  self.actionability +
  self.timeliness
}

///|
pub(all) struct Scored {
  item : Item
  score : Score
}
