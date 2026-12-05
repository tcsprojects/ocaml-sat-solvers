type parsedSolution =
    ParsedSat of int list
  | ParsedUnsat
  | ParsedError of string
