# PDF company stamp and signature

The PDF details sheet has an optional, expandable company authorisation section.
The user can choose stamp only, signature only, or both. Stamps are uploaded;
signatures can be uploaded or drawn on screen. A preview shows the selected
marks and company/signatory details before export.

Authorisation appears at the bottom of the final PDF page, after the verification
records. It moves to a new page when needed rather than covering report content.
Both Standard and Compact templates support the same authorisation options.

These are visible, user-supplied images, not certificate-backed digital
signatures. The editor and exported PDF say this explicitly. No certificate,
private key, trust chain, or external signing service is used.

Company stamps are saved as app-owned PNG copies in the local documents folder,
with lightweight metadata in SharedPreferences. They are saved on report
generation or with the explicit Save button. The saved library supports reuse
and confirmed deletion. Original gallery images and existing PDFs are never
deleted or changed. Signatures are not saved in the stamp library.

The existing `PremiumFeature.pdfReports` access check covers the whole export,
including authorisation and saved-stamp selection. There is no additional
branding gate or extra rewarded-ad charge. A PDF reward is still consumed only
after successful generation. Product IDs, verification, billing and the source
free-launch default are unchanged.

Reports without authorisation retain the existing version-2 proof identity.
Authorised reports use version 3, binding company/signatory metadata and the
normalised stamp/signature image hashes into the report proof ID. The evidence
set ID remains based only on the original capture hashes and sizes.
