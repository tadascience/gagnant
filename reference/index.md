# Package index

## Chat

- [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md)
  : Ask a model
- [`chat_text()`](https://tada.science/gagnant/reference/chat_results.md)
  [`chat_data()`](https://tada.science/gagnant/reference/chat_results.md)
  [`chat_sources()`](https://tada.science/gagnant/reference/chat_results.md)
  [`chat_usage()`](https://tada.science/gagnant/reference/chat_results.md)
  : Work with the reply of a model
- [`tool_function()`](https://tada.science/gagnant/reference/chat_tools.md)
  [`chat_tool_calls()`](https://tada.science/gagnant/reference/chat_tools.md)
  [`chat_tool_results()`](https://tada.science/gagnant/reference/chat_tools.md)
  : Let a model ask for R functions to be called
- [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md) :
  Let a model read the documents of a folder

## Conversations

Mistral keeps the history. About to be deprecated by Mistral.

- [`conversation_start()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_append()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_restart()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_history()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_list()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_get()`](https://tada.science/gagnant/reference/conversations.md)
  [`conversation_delete()`](https://tada.science/gagnant/reference/conversations.md)
  : Conversations stored by Mistral

## Libraries

Mistral stores and searches the documents. Experimental.

- [`library_create()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_list()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_get()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_delete()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_upload()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_documents()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_wait()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_text()`](https://tada.science/gagnant/reference/libraries.md)
  [`library_remove()`](https://tada.science/gagnant/reference/libraries.md)
  : Libraries of documents, searched by Mistral

## Search in documents

Without a conversation. Experimental.

- [`index_create()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_get()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_list()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_add()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_search()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_remove()`](https://tada.science/gagnant/reference/search_index.md)
  [`index_delete()`](https://tada.science/gagnant/reference/search_index.md)
  : Search in many documents

## Documents

- [`ocr()`](https://tada.science/gagnant/reference/ocr.md) : Extract the
  text of a document
- [`ocr_markdown()`](https://tada.science/gagnant/reference/ocr_results.md)
  [`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md)
  [`ocr_save_images()`](https://tada.science/gagnant/reference/ocr_results.md)
  : Work with the result of OCR

## Audio

- [`transcribe()`](https://tada.science/gagnant/reference/transcribe.md)
  [`transcription_text()`](https://tada.science/gagnant/reference/transcribe.md)
  [`transcription_segments()`](https://tada.science/gagnant/reference/transcribe.md)
  : Transcribe audio
- [`speak()`](https://tada.science/gagnant/reference/speak.md)
  [`voices()`](https://tada.science/gagnant/reference/speak.md) : Turn
  text into speech

## Batch

Many requests, for half the price.

- [`batch_chat()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_ocr()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_create()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_get()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_wait()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_results()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_list()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_cancel()`](https://tada.science/gagnant/reference/batch.md)
  [`batch_delete()`](https://tada.science/gagnant/reference/batch.md) :
  Send many requests at once, for half the price

## Embeddings

- [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md)
  : Turn text into numbers that capture its meaning

## Code and moderation

- [`code_complete()`](https://tada.science/gagnant/reference/code_complete.md)
  : Complete code
- [`moderate()`](https://tada.science/gagnant/reference/moderate.md) :
  Find harmful or personal content

## Prompts and skills

Stored at Mistral, with versions. Experimental.

- [`prompt_list()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_get()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_create()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_update()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_delete()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_versions()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_version_create()`](https://tada.science/gagnant/reference/prompts.md)
  [`prompt_version_update()`](https://tada.science/gagnant/reference/prompts.md)
  : Prompts stored at Mistral
- [`skill_list()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_get()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_create()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_update()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_delete()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_versions()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_version_create()`](https://tada.science/gagnant/reference/skills.md)
  [`skill_version_update()`](https://tada.science/gagnant/reference/skills.md)
  : Skills stored at Mistral

## Workflows

- [`workflow_list()`](https://tada.science/gagnant/reference/workflows.md)
  [`workflow_get()`](https://tada.science/gagnant/reference/workflows.md)
  [`workflow_start()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_list()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_get()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_logs()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_signal()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_query()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_update()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_cancel()`](https://tada.science/gagnant/reference/workflows.md)
  [`execution_terminate()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_list()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_get()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_create()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_pause()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_resume()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_trigger()`](https://tada.science/gagnant/reference/workflows.md)
  [`schedule_delete()`](https://tada.science/gagnant/reference/workflows.md)
  : Run workflows

## Files

- [`file_upload()`](https://tada.science/gagnant/reference/files.md)
  [`file_list()`](https://tada.science/gagnant/reference/files.md)
  [`file_get()`](https://tada.science/gagnant/reference/files.md)
  [`file_download()`](https://tada.science/gagnant/reference/files.md)
  [`file_url()`](https://tada.science/gagnant/reference/files.md)
  [`file_delete()`](https://tada.science/gagnant/reference/files.md) :
  Files stored by Mistral

## Models

- [`models()`](https://tada.science/gagnant/reference/models.md) : List
  the available models

## Settings

- [`regions`](https://tada.science/gagnant/reference/regions.md) :
  Process data in the European Union or in the United States
