# Run workflows

Start workflows, follow them, and run them on a schedule.

The code of a workflow is in Python and runs in a worker, on your side:
see the [documentation](https://docs.mistral.ai/studio/workflows). These
functions are for workflows that are already there.

- `workflow_list()` lists the workflows.

- `workflow_get()` retrieves a workflow.

- `workflow_start()` starts a workflow.

- `execution_list()` lists the executions, the last one first.

- `execution_get()` retrieves an execution, with its status and its
  result.

- `execution_logs()` lists what an execution logged.

- `execution_signal()` sends a signal to an execution, such as an
  approval that it waits for.

- `execution_query()` asks an execution about its state. The answer is
  in `result`.

- `execution_update()` changes the state of an execution, and returns
  the answer in `result`.

- `execution_cancel()` asks an execution to stop, which lets it clean
  up.

- `execution_terminate()` stops an execution at once.

- `schedule_list()` lists the schedules.

- `schedule_get()` retrieves a schedule, with its next executions.

- `schedule_create()` runs a workflow on a schedule.

- `schedule_pause()` pauses a schedule.

- `schedule_resume()` resumes a schedule.

- `schedule_trigger()` runs the workflow now, once.

- `schedule_delete()` deletes a schedule.

## Usage

``` r
workflow_list(
  ...,
  status = NULL,
  include_shared = NULL,
  deployment = NULL,
  archived = NULL,
  tags = NULL,
  exclude_tags = NULL,
  sort_by = NULL,
  order = NULL,
  search = NULL,
  max = Inf
)

workflow_get(workflow)

workflow_start(
  workflow,
  ...,
  input = NULL,
  wait_for_result = NULL,
  timeout_seconds = NULL,
  deployment = NULL
)

execution_list(
  ...,
  workflow = NULL,
  root_execution_id = NULL,
  search = NULL,
  status = NULL,
  deployment = NULL,
  sort_by = NULL,
  order = NULL,
  start_time_after = NULL,
  start_time_before = NULL,
  end_time_after = NULL,
  end_time_before = NULL,
  workflow_tags = NULL,
  exclude_workflow_tags = NULL,
  max = Inf
)

execution_get(execution)

execution_logs(
  execution,
  ...,
  after = NULL,
  before = NULL,
  order = NULL,
  max = Inf
)

execution_signal(execution, name, ..., input = NULL)

execution_query(execution, name, ..., input = NULL)

execution_update(execution, name, ..., input = NULL)

execution_cancel(execution)

execution_terminate(execution)

schedule_list(
  ...,
  workflow_name = NULL,
  status = NULL,
  search = NULL,
  max = Inf
)

schedule_get(schedule)

schedule_create(definition, workflow, ..., deployment = NULL)

schedule_pause(schedule, ..., note = NULL)

schedule_resume(schedule, ..., note = NULL)

schedule_trigger(schedule)

schedule_delete(schedule)
```

## Arguments

- ...:

  These dots are for future extensions and must be empty.

- status:

  Only list those with this status.

- include_shared:

  `FALSE` leaves out the shared workflows.

- deployment:

  The name of a deployment.

- archived:

  `TRUE` only lists archived workflows, and `FALSE` the others. The
  default is all.

- tags:

  Only list workflows that have all these tags.

- exclude_tags:

  Do not list workflows that have one of these tags.

- sort_by:

  The field to sort by. For executions, `"start_time"` or `"end_time"`.

- order:

  `"asc"` or `"desc"`.

- search:

  Only list those with this text in their name, description or
  identifier.

- max:

  Maximum number of rows.

- workflow:

  A workflow from `workflow_get()` or `workflow_list()`, its name, or
  its identifier.

- input:

  The input: a named list, with what the workflow expects.

- wait_for_result:

  Wait for the end, and return the result? For a workflow that takes
  long, use `execution_get()` instead.

- timeout_seconds:

  With `wait_for_result = TRUE`, the maximum time to wait.

- root_execution_id:

  Only list this execution, and those that it started.

- start_time_after:

  Only list executions that started then or later: a time, as a string
  such as `"2026-12-01T00:00:00Z"`.

- start_time_before:

  Only list executions that started then or before.

- end_time_after:

  Only list executions that ended then or later.

- end_time_before:

  Only list executions that ended then or before.

- workflow_tags:

  Only list executions of workflows that have all these tags.

- exclude_workflow_tags:

  Do not list executions of workflows that have one of these tags.

- execution:

  An execution from one of these functions, or its identifier.

- after:

  Only list what was logged at this time or later: a string such as
  `"2026-12-01T00:00:00Z"`.

- before:

  Only list what was logged before this time.

- name:

  The name of the signal, the query or the update, in the code of the
  workflow.

- workflow_name:

  Only list schedules of the workflow with this name.

- schedule:

  A schedule from one of these functions, or its identifier.

- definition:

  A named list, with the `input` of the workflow, and when to run it:
  `cron_expressions`, `calendars` or `intervals`, and `time_zone_name`.

- note:

  A note about the change.

## Value

- `workflow_start()`, `execution_get()`: a `gagnant_execution` object, a
  list with the fields that the API returned.

- `execution_query()`: a `gagnant_query` object, a list with the fields
  that the API returned.

- `schedule_get()`, `schedule_create()`: a `gagnant_schedule` object, a
  list with the fields that the API returned.

- `execution_signal()`: a `gagnant_signal` object, a list with the
  fields that the API returned.

- `execution_update()`: a `gagnant_update` object, a list with the
  fields that the API returned.

- `workflow_get()`: a `gagnant_workflow` object, a list with the fields
  that the API returned.

- `execution_list()`: a tibble. The `execution` column holds the
  objects.

- `execution_logs()`: a tibble. The `log` column holds the objects.

- `schedule_list()`: a tibble. The `schedule` column holds the objects.

- `workflow_list()`: a tibble. The `workflow` column holds the objects.

- `execution_cancel()`, `execution_terminate()`, `schedule_pause()`,
  `schedule_resume()`, `schedule_trigger()`, `schedule_delete()`:
  `NULL`, invisibly.

## Status

The `status` of an execution is `"RUNNING"` or `"RETRYING_AFTER_ERROR"`.
Once it has ended, it is `"COMPLETED"`, `"FAILED"`, `"CANCELED"`,
`"TERMINATED"`, `"TIMED_OUT"` or `"CONTINUED_AS_NEW"`. A completed
execution has a `result`.

## Examples

``` r
if (FALSE) { # \dontrun{
workflow_list()

# start, and look later
execution <- workflow_start("monthly-report", input = list(month = "2026-12"))
execution <- execution_get(execution)
execution$status
execution$result

# every Monday at 9
schedule <- schedule_create(
  list(cron_expressions = "0 9 * * 1", time_zone_name = "Europe/Paris"),
  workflow = "monthly-report"
)
schedule_pause(schedule, note = "Holidays")
schedule_delete(schedule)
} # }
```
