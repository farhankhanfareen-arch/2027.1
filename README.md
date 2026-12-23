# Labour Manager

Files: `index.html` (the app: React, Tailwind, Supabase) and `schema.sql` (database). No build step.

## Setup
1. Create a free project at supabase.com.
2. SQL Editor: paste all of `schema.sql` and click Run.
3. Authentication > Users > Add user (your email and password). Copy the user's UID.
4. In SQL Editor run: `insert into admins values ('PASTE-UID');`
5. In Authentication settings, turn off new user sign-ups.
6. Copy the Project URL and the anon (public) key from the API settings into the top of the script in `index.html`. Never use the service_role key.

## Run on your computer
In this folder run `python -m http.server 8000` and open http://localhost:8000

## Put it online
Go to app.netlify.com/drop and drag this folder onto the page. Open the link on your phone and choose "Add to Home screen".

## How it works
- Employee balance = earnings (shifts × rate) minus advances and salary paid. A negative balance means you paid extra.
- Each work entry keeps the rate used at the time, so raising a wage does not change old records.
- Work status (Paid, Part paid, Pending) is worked out automatically: payments settle the oldest work first.
- Deleting a work entry keeps money already received from the customer. Delete it on the customer's page if it was a mistake.
- Employees with history cannot be deleted. Set them to Inactive.
- Two workers with the same name: add a surname or village to the name.
- An unsaved new work entry is kept as a draft on that device.
- Photos are stored in a public bucket: anyone who has a photo's exact link can view it.
- Export a backup regularly using the Excel buttons.
