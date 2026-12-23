test_that("as_messages() uses names as roles, and user by default", {
  expect_equal(
    as_messages("hello", assistant = "hi"),
    list(
      list(role = "user", content = "hello"),
      list(role = "assistant", content = "hi")
    )
  )
})

test_that("as_messages() continues a previous chat", {
  previous <- tibble::tibble(role = c("user", "assistant"), content = c("a", "b"))
  class(previous) <- c("chat_tibble", class(previous))

  expect_equal(
    as_messages(previous, "c"),
    list(
      list(role = "user", content = "a"),
      list(role = "assistant", content = "b"),
      list(role = "user", content = "c")
    )
  )
})

test_that("as_messages() rejects what is not a single string", {
  expect_error(as_messages(c("a", "b")), "single string")
})
