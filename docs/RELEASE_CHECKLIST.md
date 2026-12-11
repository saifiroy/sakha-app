# Sakha release checklist

Do not release as a real emergency product until all items below have an owner and test evidence.

- [ ] All test/demo language is either removed after implementation or remains clear to users.
- [ ] SOS event state is handled by a reliable backend, not just a local screen timer.
- [ ] Push alerts reach the right verified contacts and have documented delivery/acknowledgement semantics.
- [ ] Offline, permission-denied, force-stop, reboot, battery saver and app-killed scenarios have tests.
- [ ] Voice detection false-positive and false-negative rates are measured across accents and traffic noise.
- [ ] Background microphone/camera behavior complies with each OS version and store rules.
- [ ] Location timestamps and accuracy are visible; stale positions are not labelled as live.
- [ ] Contact verification, account abuse prevention, encryption, retention and deletion are implemented.
- [ ] Users can opt in to each sensitive feature and see when protection is active.
- [ ] Emergency-number and authority integrations are described accurately and formally authorized where required.
- [ ] Accessibility review and user testing are done with informed consent.
- [ ] Real privacy policy, support contact, store screenshots, age rating and data disclosures are complete.
- [ ] Store listing does not make unsupported life-safety guarantees.
