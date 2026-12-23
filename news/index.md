# Changelog

## gagnant (development version)

First version for CRAN. The package was called `mistral.ai` before, and
has been written again: its functions have new names, and it no longer
depends on ellmer.

- Read documents with
  [`ocr()`](https://mistral.tada.science/reference/ocr.md),
  [`ocr_markdown()`](https://mistral.tada.science/reference/ocr_results.md),
  [`ocr_pages()`](https://mistral.tada.science/reference/ocr_results.md)
  and
  [`ocr_save_images()`](https://mistral.tada.science/reference/ocr_results.md).
- Chat with
  [`chat_complete()`](https://mistral.tada.science/reference/chat_complete.md),
  with documents, images, structured data, streaming and tools.
  [`tool_ocr()`](https://mistral.tada.science/reference/tool_ocr.md)
  lets a model read the documents of a folder.
- Search in many documents with
  [`index_create()`](https://mistral.tada.science/reference/search_index.md),
  [`index_add()`](https://mistral.tada.science/reference/search_index.md)
  and
  [`index_search()`](https://mistral.tada.science/reference/search_index.md),
  or with
  [`embeddings()`](https://mistral.tada.science/reference/embeddings.md).
- Send many requests for half the price with
  [`batch_chat()`](https://mistral.tada.science/reference/batch.md) and
  [`batch_ocr()`](https://mistral.tada.science/reference/batch.md).
- Turn audio into text with
  [`transcribe()`](https://mistral.tada.science/reference/transcribe.md),
  and text into audio with
  [`speak()`](https://mistral.tada.science/reference/speak.md).
- Complete code with
  [`code_complete()`](https://mistral.tada.science/reference/code_complete.md),
  and check texts with
  [`moderate()`](https://mistral.tada.science/reference/moderate.md).
- Keep files, conversations, libraries, prompts and skills at Mistral,
  and run workflows.
