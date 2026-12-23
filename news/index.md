# Changelog

## gagnant (development version)

First version for CRAN. The package was called `mistral.ai` before, and
has been written again: its functions have new names, and it no longer
depends on ellmer.

- Read documents with
  [`ocr()`](https://tada.science/gagnant/reference/ocr.md),
  [`ocr_markdown()`](https://tada.science/gagnant/reference/ocr_results.md),
  [`ocr_pages()`](https://tada.science/gagnant/reference/ocr_results.md)
  and
  [`ocr_save_images()`](https://tada.science/gagnant/reference/ocr_results.md).
- Chat with
  [`chat_complete()`](https://tada.science/gagnant/reference/chat_complete.md),
  with documents, images, structured data, streaming and tools.
  [`tool_ocr()`](https://tada.science/gagnant/reference/tool_ocr.md)
  lets a model read the documents of a folder.
- Search in many documents with
  [`index_create()`](https://tada.science/gagnant/reference/search_index.md),
  [`index_add()`](https://tada.science/gagnant/reference/search_index.md)
  and
  [`index_search()`](https://tada.science/gagnant/reference/search_index.md),
  or with
  [`embeddings()`](https://tada.science/gagnant/reference/embeddings.md).
- Send many requests for half the price with
  [`batch_chat()`](https://tada.science/gagnant/reference/batch.md) and
  [`batch_ocr()`](https://tada.science/gagnant/reference/batch.md).
- Turn audio into text with
  [`transcribe()`](https://tada.science/gagnant/reference/transcribe.md),
  and text into audio with
  [`speak()`](https://tada.science/gagnant/reference/speak.md).
- Complete code with
  [`code_complete()`](https://tada.science/gagnant/reference/code_complete.md),
  and check texts with
  [`moderate()`](https://tada.science/gagnant/reference/moderate.md).
- Keep files, conversations, libraries, prompts and skills at Mistral,
  and run workflows.
