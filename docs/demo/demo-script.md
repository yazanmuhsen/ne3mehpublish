# Ne3meh demo script

Two phones (a Donator and a Charity) plus one administrator. About 10 minutes.

## Two ways to show it

| | Browser demo | Full system |
|---|---|---|
| What it is | The real app screens with sample data that lives in the browser | App + backend + database + worker |
| Needs | Only the link | A laptop running the backend (see the README, "Demo kit") |
| Data | Sample data, resets on reload, the two "phones" do not see each other's actions | Real records, both phones see each other's actions and get notifications |
| Link | https://yazanmuhsen.github.io/ne3mehpublish/ | your own machine |

For teammates and a quick look, use the browser demo. For the supervisor demo of the whole system, use the full system with the demo data (`python -m app.demo_seed`).

## Accounts (development only, one shared password, see `backend/app/seed.py`)

| Who | Email | Language |
|---|---|---|
| Donator, "مطعم الياسمين" (restaurant) | donator@ne3meh.test | Arabic |
| Charity, "جمعية الخير الخيرية" | receiver@ne3meh.test | Arabic |
| School (volunteer provider) | school@ne3meh.test | English |
| Volunteer group | volunteer@ne3meh.test | English |
| Administrator | admin@ne3meh.test | English |
| Waiting for approval | pending@ne3meh.test | Arabic |
| Second donator, "مخبز السنابل" (demo data only) | bakery@ne3meh.test | Arabic |
| Second charity, "Sanabel Orphans Care" (demo data only) | orphans@ne3meh.test | English |

In the browser demo the sign-in screen has one-tap buttons for these accounts.

## What the demo data already contains (full system)

- An agreed donation in progress (rice and chicken meals) with a chat and an agreed handoff time.
- A completed donation (basmati rice, 24 of 25 kg received) with a review from each side.
- A donation Under Review (winter jackets): a no-show report from the charity and "did not happen" from the donator.
- A proposal waiting for both sides, and one the charity has already accepted.
- A described donation read by the AI into two Drafts.
- Two volunteer opportunities with applications (one accepted, one waiting).
- A featured organization on the home screens.

## The story

### 1. Registration and approval (administrator, 1 min)
1. Phone A: open the app, switch language on the welcome screen to show Arabic (right to left) and English.
2. Register a new business, or sign in as `pending@ne3meh.test` to show the "under review" screen.
3. Administrator: Review queue, open the pending account, view the document, Approve. The organization gets a notification and can now use the app.

### 2. A donation from offer to handoff (both phones, 4 min)
1. Phone A (Donator): New offer. For example 20 kg rice, category Packaged food, collection window tomorrow.
2. Phone B (Charity): New request for rice, 30 kg.
3. Both phones: Match proposals. Open the proposal and show the score table (item type, quantity, distance, collection times, urgency) and the explanation. The backend computes the score; the AI only says whether two item names mean the same thing.
4. Charity accepts, then Donator accepts. The donation is confirmed and the address and contacts appear for both.
5. Open the donation: send a chat message from each phone, propose a handoff time on one phone and accept it on the other.
6. On the day: Donator marks "handed over", Charity confirms "received" with the received quantity. The donation is Completed.
7. Each side leaves a review. Show the ratings on the organization's public profile.

### 3. Describe a donation in your own words (Donator, 1 min)
1. Describe your donation: type "15 kg rice and 4 boxes baby milk, expires 2027-03-01".
2. The result becomes Drafts. Nothing is published until the Donator checks and confirms each Draft (the AI never decides).
3. Without an AI key the system still works: the manual form is always there.

### 4. When something goes wrong (1 min)
1. Open the jackets donation (Under Review). Show the report and the two different answers.
2. Administrator: Under Review list, open it, read the chat (allowed only because there is an open report), and resolve it.

### 5. Volunteering (School, 1 min)
1. Charity: My opportunities, show "Food parcel packing day".
2. School: Volunteer opportunities, apply with a number of participants.
3. Charity accepts the application.

### 6. Administrator tour (1 min)
Home dashboard, organization search, action log (every administrator action is recorded), monitoring, impact and recognition, settings (limits and weights are settings, not code).

## If something is asked

- "Is this real data?" Browser demo: sample data. Full system: real records in the database, made through the API by the demo kit.
- "Is the AI real?" The provider for Anthropic is built and tested with recorded answers. It needs an API key to run (open question Q-25). Until then a built-in stand-in answers.
- "Push notifications?" The in-app notification centre works. Phone push needs the Firebase project files and an Apple account (Q-17).
