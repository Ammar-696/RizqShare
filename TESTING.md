# RizqShare verification

## Automated checks on the Android 17 emulator

- Five local tests passed, including role selection, saving a favorite, opening the donation form, switching theme and switching modes from Profile, opening About, finding directions and confirming a PIN to display the receipt. The workflow tests also cover cancellation, contact clearing, expiry sorting, notification state, search, edit, deletion, expiry and PIN checks.
- One Spark integration test passed using local Firebase Authentication and Firestore emulators. It tested network loss, rejection of offline posting, reconnection, profile restoration, switching modes with the same UID, hiding the member?s own listing in Recipient mode, donor posting, recipient claim, refusal of a wrong PIN and a completed pickup.
- The Firestore rules suite and the separate JavaScript backend mock passed.
- The full two-account workflow was tested against emulators. A live two-device test is still pending. Windows Application Control blocked the native Windows test runner and Android release compiler. Android integration tests ran successfully.

## Manual acceptance checklist
Record actual results and screenshots on your own device. These are expected outcomes.

| Action | Expected result |
|---|---|
| Leave name or description blank, try zero servings | Form blocks submission |
| Add food using gallery and a two-hour window | Card shows photo and time left |
| Edit quantity and relaunch demo | Updated quantity remains |
| Delete an open donation | Confirmation appears and listing disappears |
| Search in mixed case and apply a dietary tag | Only matching available meals appear |
| Deny location or camera permission | App stays usable, with an error or cancelled picker |
| Reserve a listing | It moves to Activity, with a PIN for the recipient |
| Use a wrong PIN, then the correct one | First attempt fails, second completes the transfer |
| Check both profiles | Impact increases by the donated servings once |
| Wait until a listing expires | It leaves the available feed and cannot be claimed |
| Cloud only: attempt simultaneous claims from two accounts | Only one transaction succeeds |
| Cloud only: reset password | Reset email arrives for a registered account |
| Cloud only: search near recipient GPS position | Markers and list reflect filters, directions launch externally |
| Functions backend only: enable alerts and post within 10 km | Recipient gets notification, donor receives claim and deadline alerts |
| Cloud only: try to edit as a recipient | Edit is hidden and server rejects unauthorized changes |

Run flutter test for local state tests. Run node test/backend_mock.js from the project root to check the JavaScript claim and PIN handlers against an in-memory mock. The mock does not simulate network races, Firebase rules, message delivery or actual transaction isolation.

## Updated Spark acceptance test on two phones (pending)

1. Use the matching rules and APK on a dedicated test project. Register two accounts. Close and reopen the app, choose the other mode and confirm that the same account stays signed in. Switch back using the top bar. Use one account to donate and the other to receive. Check that mismatched password confirmation blocks registration.
2. Save fictional phone numbers. Submit feedback from each profile. Check that the admin can read both notes.
3. Post two meals with different deadlines. Verify sorting and the safety guide. Reserve one and check the donor's bell. Mark it read.
4. Explicitly share each number and open the other phone's dialer without placing calls. Cancel on the recipient phone. Check that the meal reopens and no PIN remains.
5. Reserve again and confirm that previous phone numbers cannot be read. Use the new PIN to finish. Compare the category bars on both profiles.
6. Choose and remove a local avatar. Check the empty saved list and inspect the loading cards on a slow connection.
