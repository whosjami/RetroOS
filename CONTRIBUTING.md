# Contributing

Contributions should remain reproducible and safe to publish.

- Write source, documentation, commit messages, and review discussion in
  English.
- Do not submit Apple firmware, decrypted images, IPSW contents, device dumps,
  provisioning profiles, jailbreak application bundles, credentials, private
  keys, hostnames, usernames, or absolute local paths.
- Submit Linux changes as reviewable patches against the documented upstream
  version.
- Record the exact device model, kernel commit, artifact hashes, and observed
  result for hardware tests without publishing device identifiers.
- Keep persistent storage writes out of a change unless the design includes a
  recovery procedure and has received explicit review.
- Add `Signed-off-by` lines to kernel patches when preparing them for upstream
  submission.

Bug reports should include the last visible kernel line, the boot stage that
was reached, and whether the device returned to DFU, recovery, or iOS.
