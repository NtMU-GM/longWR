# Exclude classed numeric storage such as dates and factor codes.
plain_number <- function(x) {
  is.null(dim(x)) && !is.object(x) && typeof(x) %in% c("double", "integer")
}

# Preserve numeric IDs at their original precision. Match factors by label.
validate_ids <- function(x) {
  if (is.factor(x) && is.null(dim(x))) x <- as.character(x)
  if (!(plain_number(x) || (is.character(x) && is.null(dim(x)))) ||
      anyNA(x) || anyDuplicated(x) ||
      (is.numeric(x) && any(!is.finite(x))) ||
      (is.character(x) && any(!nzchar(trimws(x))))) {
    stop("IDs must be unique, nonmissing, finite numbers or nonempty strings.")
  }
  unname(x)
}

# Return all mapped rows in input order with distinct internal column names.
# In particular, unusual external names never enter a formula or expression.
validate_schema <- function(data, id = "id", treatment = c("A0", "A1"),
                            baseline = "L0", updated = "L1", outcomes = c("B", "Y")) {
  if (!is.data.frame(data)) stop("data must be a data frame.")
  roles <- list(id = id, treatment = treatment, baseline = baseline,
                updated = updated, outcomes = outcomes)
  for (role in names(roles)) {
    x <- roles[[role]]
    if (!is.character(x) || !is.null(dim(x)) || !length(x) ||
        anyNA(x) || any(!nzchar(x))) stop("Invalid column mapping for ", role, ".")
  }
  if (length(id) != 1L || length(treatment) != 2L || length(outcomes) != 2L)
    stop("Map one ID, two ordered treatments and two ordered outcomes.")
  fields <- unlist(roles, use.names = FALSE)
  if (anyDuplicated(fields)) stop("Mapped column names must be distinct across all roles.")
  for (field in fields) {
    if (sum(names(data) %in% field) != 1L)
      stop("Expected exactly one column named '", field, "'.")
  }

  result <- data.frame(id = validate_ids(data[[id]]))
  for (field in fields[-1L]) {
    x <- data[[field]]
    if (is.logical(x) && is.null(dim(x)) && field != outcomes[2L]) x <- as.integer(x)
    if (!plain_number(x) || any(!is.finite(x)))
      stop("Column '", field, "' must contain finite numeric values.")
    if (field %in% c(treatment, outcomes[1L]) && any(!x %in% c(0, 1)))
      stop("Column '", field, "' must use binary 0/1 coding.")
    result[[ncol(result) + 1L]] <- x
  }
  names(result) <- c("id", "A0", "A1", paste0("baseline", seq_along(baseline)),
                     paste0("updated", seq_along(updated)), "B", "Y")
  result
}

# Keep the 2 x 2 table in chronological treatment order, including empty cells.
history_code <- function(d) 1L + 2L * d$A0 + d$A1

count_histories <- function(code) {
  stats::setNames(tabulate(code, nbins = 4L), c("00", "01", "10", "11"))
}

# Validate the complete ID roster before indexing any subject-level vector.
weight_object_index <- function(weights, ids, fields) {
  required <- c("id", fields)
  if (!is.list(weights) ||
      any(vapply(required, function(x) sum(names(weights) %in% x), integer(1)) != 1L)) {
    stop("A longwr_weights object must contain exactly one of each field: ",
         paste(required, collapse = " and "), ".")
  }
  keys <- validate_ids(weights[["id"]])
  index <- match_subject_ids(ids, keys)
  if (length(keys) != length(ids) || anyNA(index) || anyDuplicated(index))
    stop("Weight object IDs must match all data IDs exactly once.")
  index
}

# R matches mixed character and numeric IDs through their text labels.
# Check round-trip precision before allowing that conversion.
match_subject_ids <- function(ids, keys) {
  if (is.numeric(ids) != is.numeric(keys)) {
    numeric_ids <- if (is.numeric(ids)) ids else keys
    if (any(as.numeric(as.character(numeric_ids)) != numeric_ids))
      stop("Mixed numeric and character IDs require lossless text labels.")
  }
  match(ids, keys)
}
