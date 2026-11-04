# Training safeguards

`participant_wise_split` rejects simulated sessions. The future training step
must require a real labelled target, participant metadata, reproducible seeds,
and a documented dataset split before any model result is reported.
