const termsOfService = '''
TRAVIS AI TERMS OF SERVICE
Version 2027-01-v2
Effective January 1, 2027

1. Service and operator
TRAVIS AI is a product powered by Ashlock AI. The service operator is Samuel Sunday. Questions about these Terms can be sent to reskyashlock@gmail.com.

2. Eligibility and accounts
TRAVIS AI is free to use in this MVP. Users under 18 may use an account only after a parent or legal guardian confirms consent through the guardian email link. A user must provide accurate account and age information and keep sign-in credentials secure. Guardian confirmation is an additional safeguard; it does not replace any rights or requirements that apply where you live.

3. Acceptable use
Do not use TRAVIS AI to break the law, harm others, bypass another service's access controls, or submit content you do not have the right to use. Do not rely on AI output as a substitute for professional engineering, legal, medical, safety, or financial judgment.

4. Your content and generated output
You keep ownership of content you submit, subject to rights needed to operate the service. You give TRAVIS AI permission to process that content only to provide the features you request, protect the service, and follow a separate optional model-improvement choice if you make one. AI output may be incomplete, inaccurate, or similar to output provided to other users. Review all code and generated CAD/engineering files; validate designs and simulations with appropriate tools before use or manufacture.

5. Optional model improvement
Sharing chats for future model improvement is optional, separate from accepting these Terms, and off by default. This MVP records an adult user's choice but does not currently run a training pipeline. Chats from users under 18 are not eligible for model training. You can withdraw an adult opt-in in Privacy Settings. No chat should be treated as eligible unless an active, recorded opt-in exists.

6. Free features, ads, and availability
Free usage limits and rewarded-ad credits may change with notice. Watching an ad is optional. Credits are granted only after the ad provider verifies a completed reward. Manage or cancel a subscription in its store (Google Play or Apple App Store) or, for web subscriptions, in the Stripe billing portal. Account deletion does not cancel a store subscription. We may suspend access for abuse or security reasons and may change or discontinue features.

7. Third-party services
Some features depend on external providers described in the Privacy Policy. Their services may have separate terms, availability, and processing practices.

8. Disclaimers and liability
TRAVIS AI is provided on an available basis and does not guarantee uninterrupted or error-free responses. To the extent allowed by applicable law, Samuel Sunday is not responsible for indirect or consequential loss from reliance on generated output. Nothing in these Terms removes rights that cannot legally be excluded.

9. Changes and contact
We may update these Terms when the service changes. Material updates require renewed acceptance before continued use. Contact reskyashlock@gmail.com with questions, complaints, or account requests.
''';

const privacyPolicy = '''
TRAVIS AI PRIVACY POLICY
Version 2027-01-v2
Effective January 1, 2027

1. Who operates TRAVIS AI
TRAVIS AI is powered by Ashlock AI and operated by Samuel Sunday. Privacy and data requests: reskyashlock@gmail.com.

2. Information processed
We process your sign-in email and account identifier; date of birth and, for an under-18 account, a parent/guardian email and confirmation record; optional profile name, gender, and preferred form of address; messages, replies, usage/credit counts, and chat history; subscription product, provider, hashed purchase identifier, and expiry time; and technical request information needed to keep the service secure. If you connect GitHub and select a repository, relevant small code excerpts are sent with your request. Do not submit secrets or information you are not allowed to share.

3. How information is used
We use information to sign you in, provide chat/CAD/image requests, save history, apply free and ad-earned credits, support optional integrations, prevent abuse, answer support requests, verify subscriptions, and honor legal choices. Optional web search sends a query to the search sources shown below. Google Play and Apple process native mobile subscriptions; Stripe processes web subscriptions. TRAVIS stores purchase identifiers only as hashes and stores billing state, not full card details or raw store purchase tokens.

4. Providers and disclosures
Depending on the feature you use, information is processed by Firebase/Google for authentication; Railway for API hosting and PostgreSQL storage; Modal for AI inference; GitHub for the user-authorized read-only repository connection; Google Play Billing on Android and the Apple App Store on iOS for native subscriptions; Stripe for web subscription checkout; Google AdMob for rewarded ads and reward verification; DuckDuckGo for instant-answer searches; Wikipedia for article summaries; arXiv for paper abstracts; and Hacker News for technology headlines. Providers receive only information needed for their feature. Provider locations and retention may differ from yours. Do not connect a repository unless you are comfortable sending selected code excerpts for AI processing.

5. Model improvement choice
The optional model-improvement choice is off by default and separate from Terms acceptance. This MVP records the choice but has no active training pipeline; no conversations are currently sent to a training dataset. If a training feature is introduced, we will update this notice and obtain a fresh, explicit choice before using eligible chats. Under-18 users' chats are not eligible.

6. Storage and retention
Chat history and account/profile/consent records are stored in Railway PostgreSQL while your account is active. Search-rate records are kept only as needed for rate limiting and are removed after one day. Guardian confirmation tokens expire after 24 hours and are single-use. Request account deletion in the app; account deletion cancels a stored Stripe subscription, removes TRAVIS database records, and deletes the Firebase account. Providers may retain data under their own policies or for limited security/legal purposes.

7. Choices and requests
You can leave optional profile fields blank, disconnect GitHub, turn off model-improvement consent, or request account deletion. Contact reskyashlock@gmail.com to ask questions, access or correct information, withdraw a choice, or request deletion. We will respond and apply rights available under the laws that apply to you.

8. Children and guardians
Users under 18 need a parent or legal guardian to confirm the account through a one-time email link. The guardian must actively press the confirmation button; opening the email link alone does not grant consent. Under-18 accounts cannot opt in to model improvement. Parents/guardians can contact the email above to ask about or request deletion of a child's account.

9. Security and updates
We use access controls and reasonable safeguards but cannot promise that any online service is perfectly secure. We may update this Policy when practices change. Material changes require renewed acceptance before continued use. This notice is a product disclosure, not legal advice; local rights may provide additional protections.
''';
