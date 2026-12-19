///|
test "report escapes markup in every file and path, preserves unicode" {
  let build = @chunktrail.Build::from_vite(
    (
      #|{"商品</summary><script>":{"file":"<img>&.js","isEntry":true}}
    ),
  )
  let key = "商品</summary><script>"
  let result = build.compare(build, [key], { "<img>&.js": 1L }, {
    "<img>&.js": 3L,
  })
  let page = result.html()
  assert_true(page.contains("商品&lt;/summary&gt;&lt;script&gt;"))
  assert_true(page.contains("&lt;img&gt;&amp;.js"))
  assert_false(page.contains("<script>"))
  assert_false(page.contains("<img>"))
  assert_true(page.contains("+2 B"))
  assert_true(page.contains("max=\"3\""))
  assert_eq(page, result.html())
}

///|
test "zero scale, repeat visit and shrinking build" {
  let b = demo()
  let sizes = { "h.js": 0L, "a.js": 0L, "c.js": 0L, "c.css": 0L }
  let page = b.compare(b, ["home", "a", "a"], sizes, sizes).html()
  assert_true(page.contains("No new files"))
  assert_true(page.contains("max=\"1\""))
  assert_true(page.has_suffix("</html>"))
  assert_true(
    b.compare(b, ["home"], { "h.js": 100L }, sizes).html().contains("-100 B"),
  )
}
