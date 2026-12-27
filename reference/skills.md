# Skills stored at Mistral

A skill is a method for an assistant: when to use it, the instructions,
and files.

**Experimental**: Mistral presents this part of its API as beta.

- `skill_list()` lists the skills.

- `skill_get()` retrieves a skill, with its content.

- `skill_create()` stores a skill.

- `skill_update()` changes who can see it.

- `skill_delete()` deletes a skill, with all its versions.

- `skill_versions()` lists the versions of a skill.

- `skill_version_create()` adds a version. When nothing is new, the API
  keeps the last one.

- `skill_version_update()` changes the notes or the aliases of a
  version.

## Usage

``` r
skill_list(..., alias = NULL, sort_by = NULL, sort_direction = NULL, max = Inf)

skill_get(skill, ..., version = NULL, alias = NULL)

skill_create(
  name,
  definition,
  ...,
  notes = NULL,
  sharing_scope = NULL,
  aliases = NULL,
  workspace_relation = NULL
)

skill_update(skill, ..., sharing_scope = NULL, workspace_relation = NULL)

skill_delete(skill)

skill_versions(skill, ..., max = Inf)

skill_version_create(skill, definition, ..., notes = NULL, aliases = NULL)

skill_version_update(skill, version, ..., notes = NULL, aliases = NULL)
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

- max:

  Maximum number of rows.

- skill:

  A skill from one of these functions, or its identifier.

- version:

  The number of a version. The default is the last one.

- name:

  The name, such as `"support-reply"`.

- definition:

  The content: a string, or a list with `content` and `variables`.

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

- `skill_get()`, `skill_create()`, `skill_update()`,
  `skill_version_update()`: a `gagnant_skill` object, a list with the
  fields that the API returned.

- `skill_version_create()`: a `gagnant_skill_version` object, a list
  with the fields that the API returned.

- `skill_list()`: a tibble. The `skill` column holds the objects.

- `skill_versions()`: a tibble. The `skill_version` column holds the
  objects.

- `skill_delete()`: `NULL`, invisibly.

## Versions and aliases

They work as for
[prompts](https://tada.science/gagnant/reference/prompts.md).

## Examples

``` r
if (FALSE) { # \dontrun{
skill <- skill_create("review-r-code", list(
  description = "Use it to review R code.",
  body = "Check that each exported function has an example."
))
skill_versions(skill)
skill_delete(skill)
} # }
```
