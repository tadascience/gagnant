# What is covered

The Mistral API has 372 operations, and gagnant has functions for 77 of
them. An operation is a method and a path, such as `POST /v1/ocr`.

## Covered

| Part of the API | Functions | Operations | Left out |
|----|----|----|----|
| Chat | [`chat_complete()`](https://mistral.tada.science/reference/chat_complete.md) | 1 of 1 |  |
| OCR | [`ocr()`](https://mistral.tada.science/reference/ocr.md) | 1 of 1 |  |
| Files | [`file_upload()`](https://mistral.tada.science/reference/files.md), [`file_list()`](https://mistral.tada.science/reference/files.md), [`file_get()`](https://mistral.tada.science/reference/files.md), [`file_delete()`](https://mistral.tada.science/reference/files.md), [`file_download()`](https://mistral.tada.science/reference/files.md), [`file_url()`](https://mistral.tada.science/reference/files.md) | 6 of 6 |  |
| Models | [`models()`](https://mistral.tada.science/reference/models.md) | 1 of 6 | Retrieving one model, and changing fine-tuned models. |
| Embeddings | [`embeddings()`](https://mistral.tada.science/reference/embeddings.md) | 1 of 1 |  |
| Batches | [`batch_create()`](https://mistral.tada.science/reference/batch.md), [`batch_get()`](https://mistral.tada.science/reference/batch.md), [`batch_list()`](https://mistral.tada.science/reference/batch.md), [`batch_cancel()`](https://mistral.tada.science/reference/batch.md), [`batch_delete()`](https://mistral.tada.science/reference/batch.md) | 5 of 5 |  |
| Code completion | [`code_complete()`](https://mistral.tada.science/reference/code_complete.md) | 1 of 1 |  |
| Moderation | [`moderate()`](https://mistral.tada.science/reference/moderate.md) | 2 of 2 |  |
| Transcription | [`transcribe()`](https://mistral.tada.science/reference/transcribe.md) | 1 of 1 |  |
| Speech and voices | [`speak()`](https://mistral.tada.science/reference/speak.md), [`voices()`](https://mistral.tada.science/reference/speak.md) | 2 of 8 | Creating and changing voices. |
| Search indexes | [`index_create()`](https://mistral.tada.science/reference/search_index.md), [`index_list()`](https://mistral.tada.science/reference/search_index.md), [`index_get()`](https://mistral.tada.science/reference/search_index.md), [`index_delete()`](https://mistral.tada.science/reference/search_index.md), [`index_add()`](https://mistral.tada.science/reference/search_index.md), [`index_remove()`](https://mistral.tada.science/reference/search_index.md), [`index_search()`](https://mistral.tada.science/reference/search_index.md) | 7 of 17 | Changing the fields of an index, reading around a passage, and summaries. |
| Conversations | [`conversation_start()`](https://mistral.tada.science/reference/conversations.md), [`conversation_append()`](https://mistral.tada.science/reference/conversations.md), [`conversation_restart()`](https://mistral.tada.science/reference/conversations.md), [`conversation_get()`](https://mistral.tada.science/reference/conversations.md), [`conversation_history()`](https://mistral.tada.science/reference/conversations.md), [`conversation_list()`](https://mistral.tada.science/reference/conversations.md), [`conversation_delete()`](https://mistral.tada.science/reference/conversations.md) | 7 of 8 | Messages without the other entries. Mistral is about to deprecate this part. |
| Libraries | [`library_create()`](https://mistral.tada.science/reference/libraries.md), [`library_list()`](https://mistral.tada.science/reference/libraries.md), [`library_get()`](https://mistral.tada.science/reference/libraries.md), [`library_delete()`](https://mistral.tada.science/reference/libraries.md), [`library_upload()`](https://mistral.tada.science/reference/libraries.md), [`library_documents()`](https://mistral.tada.science/reference/libraries.md), [`library_text()`](https://mistral.tada.science/reference/libraries.md), [`library_remove()`](https://mistral.tada.science/reference/libraries.md) | 8 of 20 | Sharing a library, and changing a library or a document. |
| Prompts | [`prompt_list()`](https://mistral.tada.science/reference/prompts.md), [`prompt_get()`](https://mistral.tada.science/reference/prompts.md), [`prompt_create()`](https://mistral.tada.science/reference/prompts.md), [`prompt_update()`](https://mistral.tada.science/reference/prompts.md), [`prompt_delete()`](https://mistral.tada.science/reference/prompts.md), [`prompt_versions()`](https://mistral.tada.science/reference/prompts.md), [`prompt_version_create()`](https://mistral.tada.science/reference/prompts.md), [`prompt_version_update()`](https://mistral.tada.science/reference/prompts.md) | 8 of 9 | One version: [`prompt_get()`](https://mistral.tada.science/reference/prompts.md) retrieves it with `version`. |
| Skills | [`skill_list()`](https://mistral.tada.science/reference/skills.md), [`skill_get()`](https://mistral.tada.science/reference/skills.md), [`skill_create()`](https://mistral.tada.science/reference/skills.md), [`skill_update()`](https://mistral.tada.science/reference/skills.md), [`skill_delete()`](https://mistral.tada.science/reference/skills.md), [`skill_versions()`](https://mistral.tada.science/reference/skills.md), [`skill_version_create()`](https://mistral.tada.science/reference/skills.md), [`skill_version_update()`](https://mistral.tada.science/reference/skills.md) | 8 of 9 | One version: [`skill_get()`](https://mistral.tada.science/reference/skills.md) retrieves it with `version`. |
| Workflows | [`workflow_list()`](https://mistral.tada.science/reference/workflows.md), [`workflow_get()`](https://mistral.tada.science/reference/workflows.md), [`workflow_start()`](https://mistral.tada.science/reference/workflows.md), [`execution_list()`](https://mistral.tada.science/reference/workflows.md), [`execution_get()`](https://mistral.tada.science/reference/workflows.md), [`execution_logs()`](https://mistral.tada.science/reference/workflows.md), [`execution_signal()`](https://mistral.tada.science/reference/workflows.md), [`execution_query()`](https://mistral.tada.science/reference/workflows.md), [`execution_update()`](https://mistral.tada.science/reference/workflows.md), [`execution_cancel()`](https://mistral.tada.science/reference/workflows.md), [`execution_terminate()`](https://mistral.tada.science/reference/workflows.md), [`schedule_list()`](https://mistral.tada.science/reference/workflows.md), [`schedule_get()`](https://mistral.tada.science/reference/workflows.md), [`schedule_create()`](https://mistral.tada.science/reference/workflows.md), [`schedule_pause()`](https://mistral.tada.science/reference/workflows.md), [`schedule_resume()`](https://mistral.tada.science/reference/workflows.md), [`schedule_trigger()`](https://mistral.tada.science/reference/workflows.md), [`schedule_delete()`](https://mistral.tada.science/reference/workflows.md) | 18 of 58 | Deployments, live streams, histories, traces, archives and changes. |

Other functions work on the results, such as
[`ocr_pages()`](https://mistral.tada.science/reference/ocr_results.md),
or combine several operations, such as
[`batch_wait()`](https://mistral.tada.science/reference/batch.md).

## Not covered

| Part of the API | Operations | Note |
|----|----|----|
| Agents | 13 | Mistral is about to deprecate this part. |
| Classification | 2 | Mistral has deprecated classifiers. |
| Observability | 67 | Only for Enterprise organizations. |
| Connectors, triggers and webhooks | 34 |  |
| Responses | 2 | Another way to get an answer from a model. |
| Realtime voice | 13 |  |
| Administration | 84 | Users, workspaces, API keys, spending and billing. |
| Others | 4 | Ingestion pipelines and watermarks. |

If you need one of these, [open an
issue](https://github.com/tadascience/gagnant/issues).
