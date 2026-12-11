> **DRAFT — must be reviewed by our supervisor/university or a qualified lawyer before use**
>
> Written by an AI assistant acting as a compliance reviewer. It is not legal advice. Everything in [SQUARE BRACKETS] must be filled in or decided by the team. Do not publish this text as it is.

# Consent and cookies: what Ne3meh needs (draft note)

**Cookies.** The Ne3meh app and API use **no cookies** and no tracking or advertising technology. Log-in works with a token the app keeps in the phone's protected storage. The web build keeps that token and the chosen language in the browser's local storage; this is storage that is strictly necessary for the service the user asked for. So a cookie banner is **not** needed as long as nobody adds analytics or advertising. If analytics are ever added, a consent choice must come first.

**Consent at registration (needed, not built yet).** Jordan's law asks for explicit prior consent with a stated purpose and period. The registration form should get:
1. A tick box, not ticked in advance: "I have read the Privacy Notice and the Terms and I agree, on behalf of [organisation]".
2. Links to both texts in Arabic and English.
3. A stored record: account, date and time, version of the texts. (This needs a small addition to the requirements and the database; the audit did not add it because the documents do not ask for it. See question Q-5.)

**Suggested short text for the registration page**

- EN: "We use your organisation's details and your contact details to verify your organisation and to arrange donations. See the Privacy Notice."
- AR: "نستخدم بيانات مؤسستكم وبيانات التواصل للتحقق من المؤسسة ولتنسيق التبرعات. راجع إشعار الخصوصية."

**Third parties that see an internet address without any consent step today:** OpenStreetMap (map pictures) and Google Fonts (typefaces are downloaded by the app at first use). Bundling the fonts inside the app removes the second one.
