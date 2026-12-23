# Package index

## Chat

- [`chat_complete()`](http://mistral.tada.science/reference/chat_complete.md)
  : Ask a model
- [`chat_text()`](http://mistral.tada.science/reference/chat_results.md)
  [`chat_data()`](http://mistral.tada.science/reference/chat_results.md)
  [`chat_sources()`](http://mistral.tada.science/reference/chat_results.md)
  [`chat_usage()`](http://mistral.tada.science/reference/chat_results.md)
  : Work with the reply of a model
- [`chat_tool()`](http://mistral.tada.science/reference/chat_tools.md)
  [`chat_tool_calls()`](http://mistral.tada.science/reference/chat_tools.md)
  [`chat_run_tools()`](http://mistral.tada.science/reference/chat_tools.md)
  : Let a model ask for R functions to be called
- [`tool_ocr()`](http://mistral.tada.science/reference/tool_ocr.md) :
  Let a model read the documents of a folder

## Conversations

Mistral keeps the history. About to be deprecated by Mistral.

- [`conversation_start()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_append()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_restart()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_history()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_list()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_get()`](http://mistral.tada.science/reference/conversations.md)
  [`conversation_delete()`](http://mistral.tada.science/reference/conversations.md)
  : Conversations stored by Mistral

## Libraries

Mistral stores and searches the documents. Experimental.

- [`library_create()`](http://mistral.tada.science/reference/libraries.md)
  [`library_list()`](http://mistral.tada.science/reference/libraries.md)
  [`library_get()`](http://mistral.tada.science/reference/libraries.md)
  [`library_delete()`](http://mistral.tada.science/reference/libraries.md)
  [`library_upload()`](http://mistral.tada.science/reference/libraries.md)
  [`library_documents()`](http://mistral.tada.science/reference/libraries.md)
  [`library_wait()`](http://mistral.tada.science/reference/libraries.md)
  [`library_text()`](http://mistral.tada.science/reference/libraries.md)
  [`library_remove()`](http://mistral.tada.science/reference/libraries.md)
  : Libraries of documents, searched by Mistral

## Search in documents

Without a conversation. Experimental.

- [`index_create()`](http://mistral.tada.science/reference/search_index.md)
  [`index_get()`](http://mistral.tada.science/reference/search_index.md)
  [`index_list()`](http://mistral.tada.science/reference/search_index.md)
  [`index_add()`](http://mistral.tada.science/reference/search_index.md)
  [`index_search()`](http://mistral.tada.science/reference/search_index.md)
  [`index_remove()`](http://mistral.tada.science/reference/search_index.md)
  [`index_delete()`](http://mistral.tada.science/reference/search_index.md)
  : Search in many documents

## Documents

- [`ocr()`](http://mistral.tada.science/reference/ocr.md) : Extract the
  text of a document
- [`ocr_markdown()`](http://mistral.tada.science/reference/ocr_results.md)
  [`ocr_pages()`](http://mistral.tada.science/reference/ocr_results.md)
  [`ocr_save_images()`](http://mistral.tada.science/reference/ocr_results.md)
  : Work with the result of OCR

## Audio

- [`transcribe()`](http://mistral.tada.science/reference/transcribe.md)
  [`transcription_text()`](http://mistral.tada.science/reference/transcribe.md)
  [`transcription_segments()`](http://mistral.tada.science/reference/transcribe.md)
  : Transcribe audio
- [`speak()`](http://mistral.tada.science/reference/speak.md)
  [`voices()`](http://mistral.tada.science/reference/speak.md) : Turn
  text into speech

## Batch

Many requests, for half the price.

- [`batch_chat()`](http://mistral.tada.science/reference/batch.md)
  [`batch_ocr()`](http://mistral.tada.science/reference/batch.md)
  [`batch_create()`](http://mistral.tada.science/reference/batch.md)
  [`batch_get()`](http://mistral.tada.science/reference/batch.md)
  [`batch_wait()`](http://mistral.tada.science/reference/batch.md)
  [`batch_results()`](http://mistral.tada.science/reference/batch.md)
  [`batch_list()`](http://mistral.tada.science/reference/batch.md)
  [`batch_cancel()`](http://mistral.tada.science/reference/batch.md)
  [`batch_delete()`](http://mistral.tada.science/reference/batch.md) :
  Send many requests at once, for half the price

## Embeddings

- [`embeddings()`](http://mistral.tada.science/reference/embeddings.md)
  : Turn text into numbers that capture its meaning

## Code and moderation

- [`code_complete()`](http://mistral.tada.science/reference/code_complete.md)
  : Complete code
- [`moderate()`](http://mistral.tada.science/reference/moderate.md) :
  Find harmful or personal content

## Prompts and skills

Stored at Mistral, with versions. Experimental.

- [`prompt_list()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_get()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_create()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_update()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_delete()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_versions()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_version_create()`](http://mistral.tada.science/reference/prompts.md)
  [`prompt_version_update()`](http://mistral.tada.science/reference/prompts.md)
  : Prompts stored at Mistral
- [`skill_list()`](http://mistral.tada.science/reference/skills.md)
  [`skill_get()`](http://mistral.tada.science/reference/skills.md)
  [`skill_create()`](http://mistral.tada.science/reference/skills.md)
  [`skill_update()`](http://mistral.tada.science/reference/skills.md)
  [`skill_delete()`](http://mistral.tada.science/reference/skills.md)
  [`skill_versions()`](http://mistral.tada.science/reference/skills.md)
  [`skill_version_create()`](http://mistral.tada.science/reference/skills.md)
  [`skill_version_update()`](http://mistral.tada.science/reference/skills.md)
  : Skills stored at Mistral

## Workflows

- [`workflow_list()`](http://mistral.tada.science/reference/workflows.md)
  [`workflow_get()`](http://mistral.tada.science/reference/workflows.md)
  [`workflow_start()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_list()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_get()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_logs()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_signal()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_query()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_update()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_cancel()`](http://mistral.tada.science/reference/workflows.md)
  [`execution_terminate()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_list()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_get()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_create()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_pause()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_resume()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_trigger()`](http://mistral.tada.science/reference/workflows.md)
  [`schedule_delete()`](http://mistral.tada.science/reference/workflows.md)
  : Run workflows

## Files

- [`file_upload()`](http://mistral.tada.science/reference/files.md)
  [`file_list()`](http://mistral.tada.science/reference/files.md)
  [`file_get()`](http://mistral.tada.science/reference/files.md)
  [`file_download()`](http://mistral.tada.science/reference/files.md)
  [`file_url()`](http://mistral.tada.science/reference/files.md)
  [`file_delete()`](http://mistral.tada.science/reference/files.md) :
  Files stored by Mistral

## Models

- [`models()`](http://mistral.tada.science/reference/models.md) : List
  the available models
