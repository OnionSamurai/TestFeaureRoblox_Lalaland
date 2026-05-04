# Module as worker, client/server as orchestrator

- **Modules** are like **workers**: they contain the logic (ground detection, surface tag check, movement mode, ice movement). Each module does one job.
- **Client** (or **server**) scripts **orchestrate** these workers: they decide when and in what order to call the modules. They don’t implement the rules; they coordinate the workflow.
- So: build modules first (workers), then use client/server scripts to orchestrate them.
