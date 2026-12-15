# Claim lifecycle and financial exchanges

[Claims documentation](README.md)

## People and routes

A claim moves between three types of user and two external organisations.

| Participant | Model | Main responsibilities |
| --- | --- | --- |
| School user | `Claims::User` | Create, edit and submit claims. Fix an invalid provider and respond to provider rejection. |
| Provider user | `Claims::ProviderUser` | Approve or reject claims during sampling. Only sees provider-visible claim statuses. |
| Support user | `Claims::SupportUser` | Create claims for schools. Send payments. Upload payer, sampling and ESFA responses. Request and approve clawbacks. |
| Payer | External organisation | Receive the payment CSV and return a response CSV. |
| ESFA | External organisation | Receive the clawback CSV and return a response CSV. |

School routes use `/schools/:school_id/claims`. Provider routes use `/providers/:provider_id/claims`. Support routes use `/support`. The complete route map is in [claims routes](../../config/routes/claims.rb).

Pundit policies control each role:

- [School claim policy](../../app/policies/claims/claim_policy.rb)
- [Support claim policy](../../app/policies/claims/support/claim_policy.rb)
- [Provider claim policies](../../app/policies/claims/providers/)

## Eligibility and training rules

School creation requires a current claim window and school eligibility under [ClaimPolicy](../../app/policies/claims/claim_policy.rb). School journeys also check acceptance of grant conditions. Support journeys have their own [policy](../../app/policies/claims/support/claim_policy.rb); they are not simply the school journey with unrestricted permissions.

[ClaimWindow](../../app/models/claims/claim_window.rb) uses inclusive dates and rejects overlapping windows. Eligibility relates schools to academic years, then to that year's windows.

[TrainingAllowance](../../app/models/claims/training_allowance.rb) calculates allowance per mentor, provider and academic year across claims, not per school independently. Previous non-draft training determines initial versus refresher training. Current-year hours exclude internal drafts and payment-not-approved claims; a claim being edited can be excluded explicitly.

[TrainingHours](../../app/models/claims/training_hours.rb) selects the initial allowance using the academic year's start date: before 1 January 2025 is 20 hours; otherwise 16. Refresher allowance is 6. These are current implementation rules, not a promise about future policy. The [hours spec](../../spec/models/claims/training_hours_spec.rb) examples cover earlier and later years; its context labels do not define the exact boundary.

## Main lifecycle

This diagram covers the principal normal path. Arrows name the operation, not a universal model state-machine guard. Controllers, policies, wizards and jobs enforce different preconditions.

```mermaid
stateDiagram-v2
    [*] --> submitted: completed new school journey
    [*] --> draft: support creates draft
    draft --> submitted: school submission
    submitted --> payment_in_progress: create payment batch
    payment_in_progress --> paid: paid response
    payment_in_progress --> payment_information_requested: unpaid response
    paid --> sampling_in_progress: upload sampling selection
    sampling_in_progress --> paid: provider approval
    sampling_in_progress --> sampling_provider_not_approved: provider rejection
    sampling_provider_not_approved --> sampling_in_progress: change provider and reset audit
    sampling_provider_not_approved --> clawback_requires_approval: support escalation after deadline
    clawback_requires_approval --> clawback_requested: support approval
    clawback_requested --> clawback_in_progress: send clawback batch
    clawback_in_progress --> clawback_complete: completed response
```

Sources: [claim services](../../app/services/claims/claim/), [payment batch](../../app/services/claims/payment/create_and_deliver.rb), [sampling batch](../../app/services/claims/sampling/create_and_deliver.rb), [clawback batch](../../app/services/claims/clawback/create_and_deliver.rb), [payer-response job](../../app/jobs/claims/payment/update_claim_with_payer_response_job.rb).

Payment-information follow-up is a separate support flow:

| From | Action / result | Evidence |
| --- | --- | --- |
| `payment_information_requested` | Confirm information sent: `payment_information_sent` | [Payment support controller](../../app/controllers/claims/support/claims/payments/claims_controller.rb) and [policy](../../app/policies/claims/support/claims/payments/claim_policy.rb) |
| `payment_information_sent` | Confirm payment: `paid` | Same controller/policy; records a business activity |
| `payment_information_requested` or `payment_information_sent` | Reject payment: `payment_not_approved` | Same controller/policy; records a business activity |
| `invalid_provider` | Select a replacement provider and resubmit: `submitted` | [InvalidProviderWizard](../../app/wizards/claims/invalid_provider_wizard.rb) and [school ClaimPolicy](../../app/policies/claims/claim_policy.rb) |

Manual payment confirmation is a different implementation path from the paid CSV response service. Do not assume it applies the same payment-detail or notification updates.

Other persisted states include `internal_draft`, `payment_information_sent`, `payment_not_approved`, `sampling_not_approved`, `invalid_provider` and `clawback_rejected`. See the [complete enum](../../app/models/claims/claim.rb) and [support routes](../../config/routes/claims.rb). Their existence does not imply a linear path through them. Exceptional support submissions can create submitted or already-paid historical claims through [SubmitOnBehalfOfSchool](../../app/services/claims/claim/submit_on_behalf_of_school.rb). That service requires payment details for paid claims and suppresses the normal paid notification by marking it sent.

### Status reference

The `Claims::Claim` status enum is the single source of truth for the claim's position in the flow. The model groups statuses into draft, active, payment, sampling, clawback and incident constants.

| Status | Meaning |
| --- | --- |
| `internal_draft` | An internal draft that is removed after it has not been updated for one day. |
| `draft` | A draft created by a support user for a school. |
| `submitted` | A claim submitted by a school and waiting for payment action. |
| `payment_in_progress` | The claim is included in a payment batch sent to the payer. |
| `payment_information_requested` | The payer reported that more information is needed. |
| `payment_information_sent` | A support user recorded that the requested information was sent. |
| `paid` | The claim passed the payment outcome or was confirmed manually. |
| `payment_not_approved` | The payer rejected the claim. |
| `sampling_in_progress` | The claim is included in a sampling selection. |
| `sampling_provider_not_approved` | The provider rejected the claim during sampling. |
| `sampling_not_approved` | A legacy or exceptional sampling status. No current code was found that sets it. |
| `clawback_requires_approval` | A support user escalated the claim for clawback approval. |
| `clawback_requested` | Clawback approval was recorded and the claim is waiting for an ESFA batch. |
| `clawback_in_progress` | The claim is included in a clawback batch sent to the ESFA. |
| `clawback_complete` | The ESFA response confirmed completion. |
| `clawback_rejected` | A legacy or exceptional clawback status. No current code was found that sets it. |
| `invalid_provider` | The claim's provider is no longer valid. No current code was found that sets it. |

## Submission sequence

```mermaid
sequenceDiagram
    actor School
    participant Controller as Claims controller
    participant Policy as Pundit policy
    participant Wizard as Claims wizard
    participant DB as Postgres
    participant Service as Claim Submit
    participant Jobs as Active Job / GoodJob
    School->>Controller: Submit journey step
    Controller->>Policy: Authorise action
    Controller->>Wizard: Save step and validate journey
    Wizard-->>Controller: Validation result
    Controller->>Wizard: Create completed claim
    Wizard->>Service: Submit school claim
    Service->>DB: Save status, actor, time, window and reference
    opt Status changed to submitted
      Service->>Jobs: Enqueue submission email
    end
```

[Submit](../../app/services/claims/claim/submit.rb) keeps an existing reference, assigns the current window when available and sends email only when status changes to submitted. See [submission tests](../../spec/services/claims/claim/submit_spec.rb). Controller/wizard responsibilities vary by journey; follow the actual controller before changing persistence.

This sequence follows the completed school [add-claim controller](../../app/controllers/claims/schools/claims/add_claim_controller.rb) and [wizard](../../app/wizards/claims/add_claim_wizard.rb). Provider approval/rejection has an additional identity restriction: the [provider policy](../../app/policies/claims/providers/claim_policy.rb) disallows auditing a claim created by the same person, including matching identities across roles.

## Payment and assurance exchanges

```mermaid
sequenceDiagram
    actor Support
    participant App as Claims
    participant Files as Active Storage
    participant Payer
    participant Jobs as GoodJob
    Support->>App: Confirm payment batch for a window
    App->>Files: Attach generated CSV
    App->>App: Mark submitted claims payment_in_progress
    App-->>Payer: Queue notification with download access
    Payer-->>Support: Return payer-response CSV
    Support->>App: Upload and confirm validated response
    App->>Files: Attach response CSV
    App->>Jobs: Enqueue collection and claim updates
    Jobs->>App: Apply paid or information-requested outcome
```

The payer exchange is file-based, not an inbound payment webhook. Outgoing payment and clawback batches create business activity records and queue email after transaction commit. An uploaded response being saved does not mean all async claim updates have completed.

| Exchange | Current contract / effect |
| --- | --- |
| Payment request | [Generator](../../app/services/claims/payments/claim/generate_csv_file.rb) defines columns including reference, school identifiers, provider, amount, submission date, status and unpaid reason. Amount is formatted in pounds. |
| Payer response | Required headers: `claim_reference`, `claim_status`, `claim_unpaid_reason`, `claim_paid_to_la`, `claim_date_paid`. Status must be lowercase `submitted`, `paid` or `unpaid`. Reference must identify a payment-in-progress claim. Unpaid requires a reason. Paid requires a recognised yes/no or true/false LA flag and a parseable payment date. |
| Sampling selection | Required headers: `claim_reference`, `sample_reason`. References must identify paid claims; reasons are required. Claims are grouped by provider and provider users are notified. |
| Clawback request | [Generator](../../app/services/claims/clawback/generate_csv_file.rb) includes original and clawback amounts. Sending moves requested claims to in-progress. |
| Clawback response | Required headers: `claim_reference`, `claim_status`. Status must be `clawback_in_progress` or `clawback_complete`; references must identify in-progress clawbacks. Only completion rows cause completion jobs. |

The upload steps require MIME type `text/csv`, parse with the configured CSV encoding and ignore rows with blank references. Review the [payer](../../app/wizards/claims/upload_payer_payment_response_wizard/upload_step.rb), [sampling](../../app/wizards/claims/upload_sampling_data_wizard/upload_step.rb) and [clawback](../../app/wizards/claims/upload_esfa_clawback_response_wizard/upload_step.rb) validators before preparing a file.

**The payment export is not a ready-to-reupload payer response.** Its generator does not include the two required payment-detail response columns. Obtain the agreed response file from the authorised payer process.

The payer-response job handles `paid` and `unpaid`; a `submitted` response leaves the claim in progress. Both collection and individual jobs restrict payment updates to payment-in-progress claims. See [job tests](../../spec/jobs/claims/payment/update_claim_with_payer_response_job_spec.rb).

## Claim activities and support views

Support actions are recorded in `Claims::ClaimActivity`. The record can link to a claim, payment, payment response, sampling or clawback. The activity page is in [the claim activities controller](../../app/controllers/claims/support/claims/claim_activities_controller.rb).

The support console provides these main views:

| Page | Route | Purpose |
| --- | --- | --- |
| All claims | `/support/claims` | List claims and download a claims CSV. |
| Payments | `/support/claims/payments` | Send payment batches and upload payer responses. |
| Sampling | `/support/claims/sampling/claims` | Review provider-approved and provider-rejected claims. |
| Clawbacks | `/support/claims/clawbacks/claims` | Review and send clawbacks. |
| Claim activities | `/support/claims/activity` | Inspect recorded support and payment actions. |
| Claim windows | `/support/claim_windows` | Create and edit claim windows. |

Outside production, support users can reset data for testing. The [database controller](../../app/controllers/claims/support/databases_controller.rb) exposes reset and revert actions. These routes are hidden in production.

## Amendments, failure and reprocessing

Provider rejection records mentor-level assurance details and an amendment notification time. The [claim](../../app/models/claims/claim.rb) computes the amendment deadline from the number of days stored on the claim (`audit_response_days`, copied from the claim window when the provider rejects the claim) and moves weekend deadlines to the next weekday. The provider's completion date uses the days stored on the provider sampling in the same way, so later changes to a claim window never move deadlines of audits that have already started. Support escalation checks that the deadline has passed. [Changing provider](../../app/services/claims/claim/change_provider.rb) recalculates claimable hours, can remove zero-hour training rows, resets assurance data and reissues sampling for audit states.

Before retrying a file or job, compare the activity record, attached file, current claim status, job results and notifications already sent. Do not assume whole-file atomicity or exactly-once processing. Do not directly edit status in a console to bypass validation.

Register supplies eligibility data by manual request. Policy sets claim windows and the other financial-process dates. The multi-year calendar was still being agreed at the October 2026 handover.

### ⚠ Gaps and open questions

> **Needs to be found.** Confirm how claims move to `invalid_provider`. The status and school repair journey exist, but no current code was found that creates it.

> **Needs to be found.** Confirm whether `internal_draft` is still used and who or what creates it.

> **Needs to be found.** Confirm whether `sampling_not_approved` and `clawback_rejected` are legacy, planned or exceptional statuses.

> **Needs to be found.** Confirm the current school process for rejected claims and how amendment evidence is sent.

> **Needs to be found.** Confirm whether manual support approval is the intended way to close a provider-rejected claim after valid evidence is received.

> **Needs to be found.** Publish agreed claim-window and financial-process dates. Confirm file ownership, response date formats, duplicate-row handling and reconciliation controls.

> **Needs to be found.** Document retry and financial correction procedures. Rehearse them in an authorised non-production environment.

> **Needs to be found.** Link approved grant conditions and funding guidance for hour limits and regional funding rates.

For diagnostics use [operations](operations.md) and [troubleshooting](troubleshooting.md).
