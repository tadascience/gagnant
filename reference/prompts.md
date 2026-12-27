# Prompts stored at Mistral

Store prompts once, with their versions, and use them in several
projects.

**Experimental**: Mistral presents this part of its API as beta.

- `prompt_list()` lists the prompts.

- `prompt_get()` retrieves a prompt, with its content.

- `prompt_create()` stores a prompt.

- `prompt_update()` changes the title, the description, or who can see
  it.

- `prompt_delete()` deletes a prompt, with all its versions.

- `prompt_versions()` lists the versions of a prompt.

- `prompt_version_create()` adds a version. When nothing is new, the API
  keeps the last one.

- `prompt_version_update()` changes the notes or the aliases of a
  version.

## Usage

``` r
prompt_list(
  ...,
  alias = NULL,
  sort_by = NULL,
  sort_direction = NULL,
  search = NULL,
  max = Inf
)

prompt_get(prompt, ..., version = NULL, alias = NULL)

prompt_create(
  name,
  definition,
  ...,
  title = NULL,
  description = NULL,
  notes = NULL,
  sharing_scope = NULL,
  aliases = NULL,
  workspace_relation = NULL
)

prompt_update(
  prompt,
  ...,
  title = NULL,
  description = NULL,
  sharing_scope = NULL,
  workspace_relation = NULL
)

prompt_delete(prompt)

prompt_versions(prompt, ..., max = Inf)

prompt_version_create(prompt, definition, ..., notes = NULL, aliases = NULL)

prompt_version_update(prompt, version, ..., notes = NULL, aliases = NULL)
```

## Arguments

- ...:

  These dots are for future extensions and must be empty.

- alias:

  An alias, to use the version that it points to.

- sort_by:

  `"created_at"`, `"last_modified_at"`, `"name"` or `"title"`.

- sort_direction:

  `"asc"` or `"desc"`.

- search:

  Only list those with this text in their name, title, description or
  content.

- max:

  Maximum number of rows.

- prompt:

  A prompt from one of these functions, its identifier, or its name
  after `prompt:`, such as `"prompt:support-reply"`.

- version:

  The number of a version. The default is the last one.

- name:

  The name, such as `"support-reply"`.

- definition:

  The content: a string, or a list with `content` and `variables`.

- title:

  A title to display.

- description:

  A description to display.

- notes:

  Notes about this version, such as what changed.

- sharing_scope:

  Who can see it: `"private"` or `"workspace"`.

- aliases:

  Names for this version, such as `"production"`. An alias is on one
  version at a time: it moves from the version that has it.

- workspace_relation:

  With `sharing_scope = "workspace"`, what the others can do. The
  default of the API is `"writer"`.

## Value

- `prompt_get()`, `prompt_create()`, `prompt_update()`,
  `prompt_version_update()`: a `gagnant_prompt` object, a list with the
  fields that the API returned.

- `prompt_version_create()`: a `gagnant_prompt_version` object, a list
  with the fields that the API returned.

- `prompt_list()`: a tibble. The `prompt` column holds the objects.

- `prompt_versions()`: a tibble. The `prompt_version` column holds the
  objects.

- `prompt_delete()`: `NULL`, invisibly.

## Versions and aliases

A change of the content makes a new version, with a number. An alias,
such as `production`, is a name for one version. Ask for an alias, and
what your code uses only changes when you move the alias.

## Variables

The content can have places to fill, such as `{{language}}`. Mistral
does not fill them: do it before you send the prompt, for example with
[`gsub()`](https://rdrr.io/r/base/grep.html).

## Examples

``` r
if (FALSE) { # \dontrun{
prompt <- prompt_create("support-reply", "Answer in {{language}}, in two sentences.")

# a new version, that production uses
prompt_version_create(prompt, "Answer in {{language}}, in one sentence.", aliases = "production")

prompt <- prompt_get("prompt:support-reply", alias = "production")
system <- gsub("{{language}}", "French", prompt$definition$content, fixed = TRUE)
chat_complete("Where is my order?", system = system)

prompt_delete(prompt)
} # }
```
