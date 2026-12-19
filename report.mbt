///|
/// Manifest strings are rendered only in text nodes.
fn escape_text(value : String) -> String {
  value
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
}

///|
fn signed(n : Int64) -> String {
  if n > 0L {
    "+\{n}"
  } else {
    n.to_string()
  }
}

///|
fn evidence(
  buf : StringBuilder,
  label : String,
  step : Step,
  scale : Int64,
) -> Unit {
  buf.write_string(
    (
      $|<section><h3>\{label} <b>\{step.bytes} B</b></h3>
      $|<meter aria-label="\{label} bytes" min="0" max="\{scale}" value="\{step.bytes}"></meter>
    ),
  )
  if step.added.is_empty() {
    buf.write_string("<p>No new files</p>")
  }
  for file in step.added {
    buf.write_string(
      (
        $|<div class="file"><b>\{file.bytes} B</b> <code>\{escape_text(file.file)}</code><ol>
      ),
    )
    for key in file.via {
      buf.write_string("<li><bdi>\{escape_text(key)}</bdi></li>")
    }
    buf.write_string("</ol></div>")
  }
  buf.write_string("</section>")
}

///|
/// Standalone, script-free report. Meter widths share one scale across all steps.
pub fn Comparison::html(self : Comparison) -> String {
  let buf = StringBuilder()
  let mut scale = 1L
  for change in self.steps {
    if change.before.bytes > scale {
      scale = change.before.bytes
    }
    if change.after.bytes > scale {
      scale = change.after.bytes
    }
  }
  buf.write_string(
    (
      $|<!doctype html>
      $|<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
      $|<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
      $|<title>ChunkTrail · Build comparison</title>
      $|<style>
      $|*{box-sizing:border-box}body{margin:0;background:#f5f7fa;color:#14283b;font:16px/1.5 system-ui,sans-serif;font-variant-numeric:tabular-nums}
      $|main{max-width:1040px;margin:auto;padding:4vw}header{background:#14283b;color:white;padding:1.6rem;border-radius:14px;margin-bottom:2rem}
      $|h1{font-size:clamp(1.6rem,4vw,2.5rem);margin:.4rem 0}small{color:#92e3ce;letter-spacing:.15em}
      $|.pair{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:1rem}details{background:white;border:1px solid #d7dfe8;border-radius:10px;padding:1rem;margin:1rem 0;overflow-wrap:anywhere}
      $|summary{cursor:pointer;font-weight:650}summary span{float:right;padding-left:.5rem}.up{color:#a0391b}.down{color:#086452}
      $|section{min-width:0}h3{font-size:1rem}b{font-variant-numeric:tabular-nums}h3 b{float:right}meter{width:100%;height:1rem;accent-color:#087961}
      $|.file{padding:.8rem 0;border-bottom:1px solid #e0e7ed}code,bdi{white-space:pre-wrap}ol{margin:.4rem 0;color:#445f76;padding-left:1.5rem;font-size:.88rem}
      $|@media(max-width:640px){.pair{grid-template-columns:1fr}}@media print{details{break-inside:avoid}}
      $|</style><main><header><small>CHUNKTRAIL / BUILD COMPARISON</small>
      $|<h1>\{self.before_bytes} B → \{self.after_bytes} B</h1>
      $|Net change <strong>\{signed(self.delta)} B</strong> · Peak extra load <strong>\{self.peak_extra_bytes} B</strong></header>
      $|<h2>Journey</h2><p>Raw JavaScript and CSS bytes. Expand a step for file paths and import chains. All bars use the same scale (0–\{scale} B).</p>
    ),
  )
  for i, change in self.steps {
    let tone = if change.delta > 0L {
      "up"
    } else if change.delta < 0L {
      "down"
    } else {
      "flat"
    }
    let expanded = if i == 0 { " open" } else { "" }
    buf.write_string(
      (
        $|<details\{expanded}><summary><span class="\{tone}">\{signed(change.delta)} B</span>
        $|\{i+1}. <bdi>\{escape_text(change.before.target)}</bdi></summary>
        $|<p>Cumulative change <b>\{signed(change.cumulative_delta)} B</b></p><div class="pair">
      ),
    )
    evidence(buf, "Baseline", change.before, scale)
    evidence(buf, "Candidate", change.after, scale)
    buf.write_string("</div></details>")
  }
  buf.write_string("</main></html>")
  buf.to_string()
}
