# Package index

## Chat

- [`chat_complete()`](https://mistral.tada.science/reference/chat_complete.md)
  : Ask a model
- [`chat_text()`](https://mistral.tada.science/reference/chat_results.md)
  [`chat_data()`](https://mistral.tada.science/reference/chat_results.md)
  [`chat_sources()`](https://mistral.tada.science/reference/chat_results.md)
  [`chat_usage()`](https://mistral.tada.science/reference/chat_results.md)
  : Work with the reply of a model
- [`chat_tool()`](https://mistral.tada.science/reference/chat_tools.md)
  [`chat_tool_calls()`](https://mistral.tada.science/reference/chat_tools.md)
  [`chat_run_tools()`](https://mistral.tada.science/reference/chat_tools.md)
  : Let a model ask for R functions to be called
- [`tool_ocr()`](https://mistral.tada.science/reference/tool_ocr.md) :
  Let a model read the documents of a folder

## Conversations

Mistral keeps the history. About to be deprecated by Mistral.

- [`conversation_start()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_append()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_restart()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_history()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_list()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_get()`](https://mistral.tada.science/reference/conversations.md)
  [`conversation_delete()`](https://mistral.tada.science/reference/conversations.md)
  : Conversations stored by Mistral

## Libraries

Mistral stores and searches the documents. Experimental.

- [`library_create()`](https://mistral.tada.science/reference/libraries.md)
  [`library_list()`](https://mistral.tada.science/reference/libraries.md)
  [`library_get()`](https://mistral.tada.science/reference/libraries.md)
  [`library_delete()`](https://mistral.tada.science/reference/libraries.md)
  [`library_upload()`](https://mistral.tada.science/reference/libraries.md)
  [`library_documents()`](https://mistral.tada.science/reference/libraries.md)
  [`library_wait()`](https://mistral.tada.science/reference/libraries.md)
  [`library_text()`](https://mistral.tada.science/reference/libraries.md)
  [`library_remove()`](https://mistral.tada.science/reference/libraries.md)
  : Libraries of documents, searched by Mistral

## Search in documents

Without a conversation. Experimental.

- [`index_create()`](https://mistral.tada.science/reference/search_index.md)
  [`index_get()`](https://mistral.tada.science/reference/search_index.md)
  [`index_list()`](https://mistral.tada.science/reference/search_index.md)
  [`index_add()`](https://mistral.tada.science/reference/search_index.md)
  [`index_search()`](https://mistral.tada.science/reference/search_index.md)
  [`index_remove()`](https://mistral.tada.science/reference/search_index.md)
  [`index_delete()`](https://mistral.tada.science/reference/search_index.md)
  : Search in many documents

## Documents

- [`ocr()`](https://mistral.tada.science/reference/ocr.md) : Extract the
  text of a document
- [`ocr_markdown()`](https://mistral.tada.science/reference/ocr_results.md)
  [`ocr_pages()`](https://mistral.tada.science/reference/ocr_results.md)
  [`ocr_save_images()`](https://mistral.tada.science/reference/ocr_results.md)
  : Work with the result of OCR

## Audio

- [`transcribe()`](https://mistral.tada.science/reference/transcribe.md)
  [`transcription_text()`](https://mistral.tada.science/reference/transcribe.md)
  [`transcription_segments()`](https://mistral.tada.science/reference/transcribe.md)
  : Transcribe audio
- [`speak()`](https://mistral.tada.science/reference/speak.md)
  [`voices()`](https://mistral.tada.science/reference/speak.md) : Turn
  text into speech

## Batch

Many requests, for half the price.

- [`batch_chat()`](https://mistral.tada.science/reference/batch.md)
  [`batch_ocr()`](https://mistral.tada.science/reference/batch.md)
  [`batch_create()`](https://mistral.tada.science/reference/batch.md)
  [`batch_get()`](https://mistral.tada.science/reference/batch.md)
  [`batch_wait()`](https://mistral.tada.science/reference/batch.md)
  [`batch_results()`](https://mistral.tada.science/reference/batch.md)
  [`batch_list()`](https://mistral.tada.science/reference/batch.md)
  [`batch_cancel()`](https://mistral.tada.science/reference/batch.md)
  [`batch_delete()`](https://mistral.tada.science/reference/batch.md) :
  Send many requests at once, for half the price

## Embeddings

- [`embeddings()`](https://mistral.tada.science/reference/embeddings.md)
  : Turn text into numbers that capture its meaning

## Code and moderation

- [`code_complete()`](https://mistral.tada.science/reference/code_complete.md)
  : Complete code
- [`moderate()`](https://mistral.tada.science/reference/moderate.md) :
  Find harmful or personal content

## Prompts and skills

Stored at Mistral, with versions. Experimental.

- [`prompt_list()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_get()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_create()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_update()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_delete()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_versions()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_version_create()`](https://mistral.tada.science/reference/prompts.md)
  [`prompt_version_update()`](https://mistral.tada.science/reference/prompts.md)
  : Prompts stored at Mistral
- [`skill_list()`](https://mistral.tada.science/reference/skills.md)
  [`skill_get()`](https://mistral.tada.science/reference/skills.md)
  [`skill_create()`](https://mistral.tada.science/reference/skills.md)
  [`skill_update()`](https://mistral.tada.science/reference/skills.md)
  [`skill_delete()`](https://mistral.tada.science/reference/skills.md)
  [`skill_versions()`](https://mistral.tada.science/reference/skills.md)
  [`skill_version_create()`](https://mistral.tada.science/reference/skills.md)
  [`skill_version_update()`](https://mistral.tada.science/reference/skills.md)
  : Skills stored at Mistral

## Workflows

- [`workflow_list()`](https://mistral.tada.science/reference/workflows.md)
  [`workflow_get()`](https://mistral.tada.science/reference/workflows.md)
  [`workflow_start()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_list()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_get()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_logs()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_signal()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_query()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_update()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_cancel()`](https://mistral.tada.science/reference/workflows.md)
  [`execution_terminate()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_list()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_get()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_create()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_pause()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_resume()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_trigger()`](https://mistral.tada.science/reference/workflows.md)
  [`schedule_delete()`](https://mistral.tada.science/reference/workflows.md)
  : Run workflows

## Files

- [`file_upload()`](https://mistral.tada.science/reference/files.md)
  [`file_list()`](https://mistral.tada.science/reference/files.md)
  [`file_get()`](https://mistral.tada.science/reference/files.md)
  [`file_download()`](https://mistral.tada.science/reference/files.md)
  [`file_url()`](https://mistral.tada.science/reference/files.md)
  [`file_delete()`](https://mistral.tada.science/reference/files.md) :
  Files stored by Mistral

## Models

- [`models()`](https://mistral.tada.science/reference/models.md) : List
  the available models
