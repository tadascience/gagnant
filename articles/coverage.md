# What is covered

The Mistral API has 372 operations, and gagnant has functions for 77 of
them. An operation is a method and a path, such as `POST /v1/ocr`.

Of the 295 others, 219 are in parts of the API that have no functions,
and 76 are left out of the parts that have some.

## Covered

| Part of the API | Functions | Operations | Left out |
|----|----|----|----|
| Chat | [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md) | 1 of 1 |  |
| OCR | [`ocr()`](https://tada.science/gagnant/reference/ocr.md) | 1 of 1 |  |
| Files | [`file_upload()`](https://tada.science/gagnant/reference/files.md), [`file_list()`](https://tada.science/gagnant/reference/files.md), [`file_get()`](https://tada.science/gagnant/reference/files.md), [`file_delete()`](https://tada.science/gagnant/reference/files.md), [`file_download()`](https://tada.science/gagnant/reference/files.md), [`file_url()`](https://tada.science/gagnant/reference/files.md) | 6 of 6 |  |
| Models | [`models()`](https://tada.science/gagnant/reference/models.md) | 1 of 6 | Retrieving one model, and changing fine-tuned models. |
| Embeddings | [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md) | 1 of 1 |  |
| Batches | [`batch_create()`](https://tada.science/gagnant/reference/batch.md), [`batch_get()`](https://tada.science/gagnant/reference/batch.md), [`batch_list()`](https://tada.science/gagnant/reference/batch.md), [`batch_cancel()`](https://tada.science/gagnant/reference/batch.md), [`batch_delete()`](https://tada.science/gagnant/reference/batch.md) | 5 of 5 |  |
| Code completion | [`code_complete()`](https://tada.science/gagnant/reference/code_complete.md) | 1 of 1 |  |
| Moderation | [`moderate()`](https://tada.science/gagnant/reference/moderate.md) | 2 of 2 |  |
| Transcription | [`transcribe()`](https://tada.science/gagnant/reference/transcribe.md) | 1 of 1 |  |
| Speech and voices | [`speak()`](https://tada.science/gagnant/reference/speak.md), [`voices()`](https://tada.science/gagnant/reference/speak.md) | 2 of 8 | Creating and changing voices. |
| Search indexes | [`index_create()`](https://tada.science/gagnant/reference/search_index.md), [`index_list()`](https://tada.science/gagnant/reference/search_index.md), [`index_get()`](https://tada.science/gagnant/reference/search_index.md), [`index_delete()`](https://tada.science/gagnant/reference/search_index.md), [`index_add()`](https://tada.science/gagnant/reference/search_index.md), [`index_remove()`](https://tada.science/gagnant/reference/search_index.md), [`index_search()`](https://tada.science/gagnant/reference/search_index.md) | 7 of 17 | Changing the fields of an index, reading around a passage, and summaries. |
| Conversations | [`conversation_start()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_append()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_restart()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_get()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_history()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_list()`](https://tada.science/gagnant/reference/conversations.md), [`conversation_delete()`](https://tada.science/gagnant/reference/conversations.md) | 7 of 8 | Messages without the other entries. Mistral is about to deprecate this part. |
| Libraries | [`library_create()`](https://tada.science/gagnant/reference/libraries.md), [`library_list()`](https://tada.science/gagnant/reference/libraries.md), [`library_get()`](https://tada.science/gagnant/reference/libraries.md), [`library_delete()`](https://tada.science/gagnant/reference/libraries.md), [`library_upload()`](https://tada.science/gagnant/reference/libraries.md), [`library_documents()`](https://tada.science/gagnant/reference/libraries.md), [`library_text()`](https://tada.science/gagnant/reference/libraries.md), [`library_remove()`](https://tada.science/gagnant/reference/libraries.md) | 8 of 20 | Sharing a library, and changing a library or a document. |
| Prompts | [`prompt_list()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_get()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_create()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_update()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_delete()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_versions()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_version_create()`](https://tada.science/gagnant/reference/prompts.md), [`prompt_version_update()`](https://tada.science/gagnant/reference/prompts.md) | 8 of 9 | One version: [`prompt_get()`](https://tada.science/gagnant/reference/prompts.md) retrieves it with `version`. |
| Skills | [`skill_list()`](https://tada.science/gagnant/reference/skills.md), [`skill_get()`](https://tada.science/gagnant/reference/skills.md), [`skill_create()`](https://tada.science/gagnant/reference/skills.md), [`skill_update()`](https://tada.science/gagnant/reference/skills.md), [`skill_delete()`](https://tada.science/gagnant/reference/skills.md), [`skill_versions()`](https://tada.science/gagnant/reference/skills.md), [`skill_version_create()`](https://tada.science/gagnant/reference/skills.md), [`skill_version_update()`](https://tada.science/gagnant/reference/skills.md) | 8 of 9 | One version: [`skill_get()`](https://tada.science/gagnant/reference/skills.md) retrieves it with `version`. |
| Workflows | [`workflow_list()`](https://tada.science/gagnant/reference/workflows.md), [`workflow_get()`](https://tada.science/gagnant/reference/workflows.md), [`workflow_start()`](https://tada.science/gagnant/reference/workflows.md), [`execution_list()`](https://tada.science/gagnant/reference/workflows.md), [`execution_get()`](https://tada.science/gagnant/reference/workflows.md), [`execution_logs()`](https://tada.science/gagnant/reference/workflows.md), [`execution_signal()`](https://tada.science/gagnant/reference/workflows.md), [`execution_query()`](https://tada.science/gagnant/reference/workflows.md), [`execution_update()`](https://tada.science/gagnant/reference/workflows.md), [`execution_cancel()`](https://tada.science/gagnant/reference/workflows.md), [`execution_terminate()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_list()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_get()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_create()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_pause()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_resume()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_trigger()`](https://tada.science/gagnant/reference/workflows.md), [`schedule_delete()`](https://tada.science/gagnant/reference/workflows.md) | 18 of 58 | Deployments, live streams, histories, traces, archives and changes. |

Other functions work on the results, such as
[`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md),
or combine several operations, such as
[`batch_wait()`](https://tada.science/gagnant/reference/batch.md).

## Not covered

| Part of the API | Operations | Note |
|----|----|----|
| Agents | 13 | Mistral is about to deprecate this part. |
| Classification | 2 | Mistral has deprecated classifiers. |
| Observability | 67 | Traces, datasets and evaluations. Only for Enterprise organizations. |
| Connectors, triggers and webhooks | 34 | Links with other services. |
| Responses | 2 | Another way to get an answer from a model. |
| Realtime voice | 13 | Live conversations by voice. |
| Administration | 84 | Users, workspaces, API keys, spending and billing. Rarely done from R. |
| Others | 4 | Ingestion pipelines and watermarks. |

## Addresses in the European Union and the United States

gagnant sends its requests to `api.mistral.ai`. Mistral also has
[addresses that process requests in the European Union or in the United
States](https://docs.mistral.ai/inference/regional-inference), which
gagnant cannot use yet. See [where your data
goes](https://tada.science/gagnant/articles/your-data.md).

## Something is missing

If you need one of these, [open an
issue](https://github.com/tadascience/gagnant/issues).
