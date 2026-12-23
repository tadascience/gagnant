# gagnant (development version)

First version for CRAN. The package was called `mistral.ai` before, and has been written again: its functions have new names, and it no longer depends on ellmer.

* Read documents with `ocr()`, `ocr_markdown()`, `ocr_pages()` and `ocr_save_images()`.
* Chat with `chat_complete()`, with documents, images, structured data, streaming and tools. `tool_ocr()` lets a model read the documents of a folder.
* Search in many documents with `index_create()`, `index_add()` and `index_search()`, or with `embeddings()`.
* Send many requests for half the price with `batch_chat()` and `batch_ocr()`.
* Turn audio into text with `transcribe()`, and text into audio with `speak()`.
* Complete code with `code_complete()`, and check texts with `moderate()`.
* Keep files, conversations, libraries, prompts and skills at Mistral, and run workflows.
