# Record Processes

The three legacy ML scoring record processes in `.record-processes.json` are retired in place (`Status: "Disabled"`, `ScheduleEnabled: false`), while the old `ml-models`, `ml-training-pipelines`, and `ml-model-scoring-bindings` metadata files are no longer shipped. Disabling the record processes in place stops runtime scoring and reconciles their scheduled jobs on existing installs without hitting FK constraints from existing `ProcessRun` rows.
