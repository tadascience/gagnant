# What is covered

The Mistral API has 372 operations, and gagnant has functions for 77 of
them. An operation is a method and a path, such as `POST /v1/ocr`.

## Covered

| Part of the API | Functions | Operations | Left out |
|----|----|----|----|
| Chat | [`chat_complete()`](http://mistral.tada.science/reference/chat_complete.md) | 1 of 1 |  |
| OCR | [`ocr()`](http://mistral.tada.science/reference/ocr.md) | 1 of 1 |  |
| Files | [`file_upload()`](http://mistral.tada.science/reference/files.md), [`file_list()`](http://mistral.tada.science/reference/files.md), [`file_get()`](http://mistral.tada.science/reference/files.md), [`file_delete()`](http://mistral.tada.science/reference/files.md), [`file_download()`](http://mistral.tada.science/reference/files.md), [`file_url()`](http://mistral.tada.science/reference/files.md) | 6 of 6 |  |
| Models | [`models()`](http://mistral.tada.science/reference/models.md) | 1 of 6 | Retrieving one model, and changing fine-tuned models. |
| Embeddings | [`embeddings()`](http://mistral.tada.science/reference/embeddings.md) | 1 of 1 |  |
| Batches | [`batch_create()`](http://mistral.tada.science/reference/batch.md), [`batch_get()`](http://mistral.tada.science/reference/batch.md), [`batch_list()`](http://mistral.tada.science/reference/batch.md), [`batch_cancel()`](http://mistral.tada.science/reference/batch.md), [`batch_delete()`](http://mistral.tada.science/reference/batch.md) | 5 of 5 |  |
| Code completion | [`code_complete()`](http://mistral.tada.science/reference/code_complete.md) | 1 of 1 |  |
| Moderation | [`moderate()`](http://mistral.tada.science/reference/moderate.md) | 2 of 2 |  |
| Transcription | [`transcribe()`](http://mistral.tada.science/reference/transcribe.md) | 1 of 1 |  |
| Speech and voices | [`speak()`](http://mistral.tada.science/reference/speak.md), [`voices()`](http://mistral.tada.science/reference/speak.md) | 2 of 8 | Creating and changing voices. |
| Search indexes | [`index_create()`](http://mistral.tada.science/reference/search_index.md), [`index_list()`](http://mistral.tada.science/reference/search_index.md), [`index_get()`](http://mistral.tada.science/reference/search_index.md), [`index_delete()`](http://mistral.tada.science/reference/search_index.md), [`index_add()`](http://mistral.tada.science/reference/search_index.md), [`index_remove()`](http://mistral.tada.science/reference/search_index.md), [`index_search()`](http://mistral.tada.science/reference/search_index.md) | 7 of 17 | Changing the fields of an index, reading around a passage, and summaries. |
| Conversations | [`conversation_start()`](http://mistral.tada.science/reference/conversations.md), [`conversation_append()`](http://mistral.tada.science/reference/conversations.md), [`conversation_restart()`](http://mistral.tada.science/reference/conversations.md), [`conversation_get()`](http://mistral.tada.science/reference/conversations.md), [`conversation_history()`](http://mistral.tada.science/reference/conversations.md), [`conversation_list()`](http://mistral.tada.science/reference/conversations.md), [`conversation_delete()`](http://mistral.tada.science/reference/conversations.md) | 7 of 8 | Messages without the other entries. Mistral is about to deprecate this part. |
| Libraries | [`library_create()`](http://mistral.tada.science/reference/libraries.md), [`library_list()`](http://mistral.tada.science/reference/libraries.md), [`library_get()`](http://mistral.tada.science/reference/libraries.md), [`library_delete()`](http://mistral.tada.science/reference/libraries.md), [`library_upload()`](http://mistral.tada.science/reference/libraries.md), [`library_documents()`](http://mistral.tada.science/reference/libraries.md), [`library_text()`](http://mistral.tada.science/reference/libraries.md), [`library_remove()`](http://mistral.tada.science/reference/libraries.md) | 8 of 20 | Sharing a library, and changing a library or a document. |
| Prompts | [`prompt_list()`](http://mistral.tada.science/reference/prompts.md), [`prompt_get()`](http://mistral.tada.science/reference/prompts.md), [`prompt_create()`](http://mistral.tada.science/reference/prompts.md), [`prompt_update()`](http://mistral.tada.science/reference/prompts.md), [`prompt_delete()`](http://mistral.tada.science/reference/prompts.md), [`prompt_versions()`](http://mistral.tada.science/reference/prompts.md), [`prompt_version_create()`](http://mistral.tada.science/reference/prompts.md), [`prompt_version_update()`](http://mistral.tada.science/reference/prompts.md) | 8 of 9 | One version: [`prompt_get()`](http://mistral.tada.science/reference/prompts.md) retrieves it with `version`. |
| Skills | [`skill_list()`](http://mistral.tada.science/reference/skills.md), [`skill_get()`](http://mistral.tada.science/reference/skills.md), [`skill_create()`](http://mistral.tada.science/reference/skills.md), [`skill_update()`](http://mistral.tada.science/reference/skills.md), [`skill_delete()`](http://mistral.tada.science/reference/skills.md), [`skill_versions()`](http://mistral.tada.science/reference/skills.md), [`skill_version_create()`](http://mistral.tada.science/reference/skills.md), [`skill_version_update()`](http://mistral.tada.science/reference/skills.md) | 8 of 9 | One version: [`skill_get()`](http://mistral.tada.science/reference/skills.md) retrieves it with `version`. |
| Workflows | [`workflow_list()`](http://mistral.tada.science/reference/workflows.md), [`workflow_get()`](http://mistral.tada.science/reference/workflows.md), [`workflow_start()`](http://mistral.tada.science/reference/workflows.md), [`execution_list()`](http://mistral.tada.science/reference/workflows.md), [`execution_get()`](http://mistral.tada.science/reference/workflows.md), [`execution_logs()`](http://mistral.tada.science/reference/workflows.md), [`execution_signal()`](http://mistral.tada.science/reference/workflows.md), [`execution_query()`](http://mistral.tada.science/reference/workflows.md), [`execution_update()`](http://mistral.tada.science/reference/workflows.md), [`execution_cancel()`](http://mistral.tada.science/reference/workflows.md), [`execution_terminate()`](http://mistral.tada.science/reference/workflows.md), [`schedule_list()`](http://mistral.tada.science/reference/workflows.md), [`schedule_get()`](http://mistral.tada.science/reference/workflows.md), [`schedule_create()`](http://mistral.tada.science/reference/workflows.md), [`schedule_pause()`](http://mistral.tada.science/reference/workflows.md), [`schedule_resume()`](http://mistral.tada.science/reference/workflows.md), [`schedule_trigger()`](http://mistral.tada.science/reference/workflows.md), [`schedule_delete()`](http://mistral.tada.science/reference/workflows.md) | 18 of 58 | Deployments, live streams, histories, traces, archives and changes. |

Other functions work on the results, such as
[`ocr_pages()`](http://mistral.tada.science/reference/ocr_results.md),
or combine several operations, such as
[`batch_wait()`](http://mistral.tada.science/reference/batch.md).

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
