# PeerLearn Product Report (v2)

## 1) Product Overview
PeerLearn is a Flutter mobile-first peer-learning platform where users can act as both:
- **Learner** (request help in skills they want to learn)
- **Teacher/Mentor** (offer skills they can teach)

The app supports end-to-end collaboration from profile creation to session requests and accepted live video sessions.

---

## 2) Core Features

### A. Account & Access
- Email/password **registration** with Supabase Auth.
- Email/password **login**.
- **Logout** from profile.
- On successful signup, app creates a minimal `profiles` row.

### B. First-Time Experience
- Splash screen + onboarding.
- Onboarding displays **only on first install/first launch** using local persistence (`shared_preferences` key: `has_seen_onboarding`).

### C. Profile Management
- Profile setup for:
  - `full_name`
  - `bio`
  - `availability`
- Editable profile screen with save/cancel behavior.
- Initials/avatar fallback rendering.

### D. Skills Domain
- **Teaching Skills**
  - Add teaching skill + proficiency level.
  - View own teaching skills list.
  - Delete teaching skill.
- **Learning Skills**
  - Add desired learning skill + preferred level.
  - View own learning skills list.
  - Delete learning skill.

### E. Mentor Discovery & Matching
- Match logic uses learner-selected skill to query DB for users who teach matching skills.
- Excludes current user from results.
- Hides mentors already requested by current learner.

### F. Session Requests
- Learner can send request with:
  - `skill_name`
  - `duration_days`
  - `preferred_dates` (single date or valid range)
- Requests are persisted as `pending`.
- Teacher can:
  - Accept
  - Reject
  - Propose date changes
- Request detail view includes rich context:
  - learner profile
  - bio
  - availability
  - teaching stack
  - learning interests

### G. Accepted Sessions & Live Calls
- Accepting request auto-generates `meeting_room`.
- Dashboard shows **real accepted sessions from DB**.
- User can open session details and join live meeting via Jitsi.

### H. Navigation & Main App Shell
- Bottom tabs:
  - Dashboard
  - Sessions
  - Profile
- Sessions module uses sub-tabs:
  - Find Mentors
  - Requests (Received / Sent)

---

## 3) User Flow by Domain

## 3.1 Learner Flow (End-to-End)
1. User installs app and opens it.
2. Splash checks `has_seen_onboarding`:
   - false => onboarding shown
   - true => skip onboarding
3. User registers or logs in.
4. User adds/updates profile details.
5. User adds one or more **Learning Skills**.
6. In `Sessions > Find Mentors`, user selects target learning skill.
7. App fetches mentors from DB (`teaching_skills` + `profiles`).
8. User taps **Request Session**.
9. User configures duration and preferred date(s).
10. App creates `session_requests` row with `pending` status.
11. User tracks status in **Sent Requests**.
12. If accepted, user sees session in dashboard active sessions and can join live call.

### Learner States
- `No learning skills` -> cannot effectively discover mentors.
- `Pending request` -> waiting for teacher action.
- `Accepted request` -> live session available.
- `Rejected request` -> request closed.

---

## 3.2 Teacher Flow (End-to-End)
1. User logs in and adds **Teaching Skills**.
2. Learner requests arrive in `Sessions > Requests > Received`.
3. Teacher opens request detail and reviews learner context.
4. Teacher action options:
   - Reject: request status -> `rejected`
   - Accept: status -> `accepted` + generate `meeting_room`
   - Change Date: update `duration_days`, `preferred_dates`, `last_updated_by`
5. Accepted sessions appear in dashboard as active sessions.
6. Teacher can open session and join live Jitsi room.

### Teacher States
- `No teaching skills` -> lower discoverability.
- `Pending received requests` -> action required.
- `Accepted` -> session ready.
- `Rejected` -> closed request.

---

## 4) Request Lifecycle Model

### Status Transitions
- Initial: `pending`
- Teacher/decision outcome:
  - `accepted`
  - `rejected`

### Date Negotiation
- `updateRequestDates()` updates:
  - `duration_days`
  - `preferred_dates`
  - `last_updated_by`

### Session Activation
- `acceptSessionWithRoom(requestId)` performs:
  - `status = accepted`
  - `meeting_room = peerlearn_session_<requestId>`

---

## 5) Backend Data Model (Used by App)

## `profiles`
Used for identity and learner/teacher profile data.
- Referenced by auth user id.
- Used in joins for displaying peer details.

## `learning_skills`
Tracks what user wants to learn.
- Key fields used:
  - `user_id`
  - `skill_name`
  - `preferred_level`
  - `created_at`

## `teaching_skills`
Tracks what user can teach.
- Key fields used:
  - `user_id`
  - `skill_name`
  - `skill_level`
  - `created_at`

## `session_requests`
Primary workflow table.
- Key fields used by app:
  - `id`
  - `sender_id`
  - `receiver_id`
  - `skill_name`
  - `status` (`pending|accepted|rejected`)
  - `duration_days`
  - `preferred_dates`
  - `last_updated_by`
  - `meeting_room`
  - `created_at`

---

## 6) Service Layer API (SupabaseService)

### Auth/Profile
- `signUp(...)`
- `signIn(...)`
- `signOut()`
- `getUserProfile()`
- `updateProfile(...)`
- `updateUserProfile(...)`
- `currentUser`

### Skills
- `getLearningSkills()` / `addLearningSkill(...)` / `deleteLearningSkill(...)`
- `getTeachingSkills()` / `addTeachingSkill(...)` / `deleteTeachingSkill(...)`

### Matching & Requests
- `getMatchedPeers(skillName)`
- `sendSessionRequest(...)`
- `getSentRequests()`
- `getReceivedRequests()`
- `getUserDetailsById(userId)`
- `updateRequestDates(...)`
- `updateRequestStatus(requestId, status)`
- `acceptSessionWithRoom(requestId)`
- `getAcceptedSessions()`

---

## 7) Technical Stack (Detailed)

### Frontend
- **Flutter** (Material 3)
- **Dart SDK**: `^3.10.1`

### Core Packages
- `supabase_flutter` – auth + DB access
- `intl` – date formatting
- `shared_preferences` – first-launch onboarding state
- `jitsi_meet_flutter_sdk` – live video sessions
- `image_picker` – media picker dependency present
- `cupertino_icons` – icon assets

### Backend Platform
- **Supabase**
  - Auth (email/password)
  - PostgreSQL storage
  - Joins and query filtering via PostgREST API

### Live Session Stack
- **Jitsi Meet public server**: `https://meet.jit.si`
- Dynamic room generation from `session_requests.id`

### App Architecture
- UI-driven, screen-per-feature architecture.
- Service-layer abstraction in `lib/services/supabase_service.dart`.
- Local widget state (`StatefulWidget`) + async data fetches.
- Route-based navigation + selective `MaterialPageRoute` transitions.

### Platforms
Project scaffold supports:
- Android
- iOS
- Web
- macOS
- Windows
- Linux

---

## 8) Current Functional Status Summary

### Working Well
- Auth + profile CRUD
- Learning/teaching skill CRUD
- DB-based mentor discovery
- Session request flow (create/view/accept/reject/change dates)
- Accepted sessions rendered on dashboard from DB
- Jitsi join flow for accepted sessions
- First-install onboarding behavior

### Known Product/Code Considerations
- Route `'/matched_peers'` still exists while `Sessions > Find Mentors` is also active (flow duplication risk).
- Some UI notes remain in comments and can be cleaned for production polish.
- Supabase URL/anon key are currently in source; production should use secured config/env strategy.

---

## 9) Suggested Next Roadmap

### Near-Term
1. Consolidate mentor discovery into one route/entry flow.
2. Add pull-to-refresh for dashboard and requests.
3. Add empty-state CTAs (e.g., “Add learning skill now”).
4. Add loading skeletons and retry actions in all async pages.

### Mid-Term
1. Add push notifications for request status changes.
2. Add profile photos (using `image_picker` + storage).
3. Add session history and basic ratings/feedback.
4. Add in-app reminders for upcoming accepted sessions.

### Production Readiness
1. Harden Supabase RLS and policy coverage.
2. Move secrets/config to environment-driven approach.
3. Expand automated tests (widget + integration).
4. Add analytics and error monitoring.

---

## 10) File/Module Pointers
- App entry/routes: `lib/main.dart`
- Splash/onboarding gate: `lib/screens/splash_screen.dart`, `lib/screens/onboarding_screen.dart`
- Dashboard: `lib/screens/dashboard_screen.dart`
- Sessions module: `lib/screens/sessions_screen.dart`
- Mentor discovery: `lib/screens/tabs/find_mentors_tab.dart`
- Requests: `lib/screens/tabs/requests_tab.dart`, `lib/screens/request_detail_screen.dart`
- Live session: `lib/screens/session_page.dart`
- Service layer: `lib/services/supabase_service.dart`

---

This report reflects the current codebase state as of **26 March 2026**.
