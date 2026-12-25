# IronLog • brief for Claude Code

This is the original specification, kept for history. The app has changed since; see README.md.

Build for me a **native training app for the Garmin fēnix 7X Pro** in Connect IQ (Monkey C). I'm a developer, and I use an iPhone. I want to run the whole workout from the wrist, and prepare the plan on a computer.

The target screen is round and touch-enabled, **280 × 280 px**. In Connect IQ, select the `fenix7xpro` profile and confirm the device variant in the SDK before building. The prototype scales the vector graphics to the screen size. In the native version, calculate the position of elements and the touch area of the ring relative to the real dimensions of the dial.

I'm attaching `IronLog.html` in version 0.3. I like the dial layout, control with the side buttons, the orange selection, and the list view. Treat them as the reference point for the watch app. The session logic code is in the final `<script>` block. The earlier large HTML section contains sample screens for preview without JavaScript. Skip it when moving the logic. The external panel next to the watch is for testing only.

## How I train

After warm-up, I usually start with the heaviest working set. I do almost every set to failure, and in the following ones I reduce the weight depending on how I feel. I don't know in advance how many reps I'll do or how many sets I'll need. I want to decide on the load change myself. The machine may be busy, so the order of exercises must stay flexible.

## Main flow

1. After launching, I immediately see the first exercise, the set number, and a large weight in kg. If a session is unfinished, I want to return to where I stopped.
2. I set the weight in steps of **1.25 kg** with the UP/DOWN buttons. In addition, I want to be able to swipe my finger around the edge of the screen like a dial. This is a virtual ring. After the first set, suggest the last weight for this exercise.
3. I press **START**. The watch counts reps from wrist movement. I see a large counter, the weight, and the set time. I decide myself when I finish the set, by pressing the same button again.
4. I immediately see the detected number of reps. I can correct it with the buttons or the dial, in steps of 1. Count the rest time from the end of the effort, including during correction.
5. On the correction screen, **START saves the result and prepares the next set**, and **BACK saves the result and goes to the next exercise**. Show both actions on the screen. After the last exercise, BACK leads to the review. Each action saves the set exactly once.

## Navigation and history

Everything should work without touch. In lists, UP/DOWN scroll, START selects, and BACK goes up one level. On the weight setting screen, BACK opens the exercises, another BACK shows the sessions. Holding UP/MENU should open or close the review from any screen. Check how this gesture works on the device. If it requires a different shortcut, keep access with the buttons and describe the change.

- **Sessions → exercises → sets → reps and weight.** On the dial, show several rows at once, as in the prototype. Highlight the selected row, mark the current exercise, and show the number of saved sets.
- Allow moving to any exercise, returning to a skipped one, and continuing the numbering. For an exercise without sets, skip the empty list and show the weight right away.
- Allow correcting the weight and reps of any earlier set, including in session history. Editing must have save and cancel. Keep the original order and times.
- Separate the workout state from the position being viewed. Opening history must not reset the counter, lose a correction, or assign an ongoing set to another exercise. Before switching exercises during effort, require the set to be finished.
- Starting a new session should keep the previous one in history. The workout must work offline.

## Plan and data

I want to enter the plan as JSON from a computer. The order of the array is the default. Example consistent with the prototype:

```json
{
  "version": 1,
  "name": "Push A",
  "exercises": [
    {"id": "bench", "name": "Flat bench", "startKg": 80},
    {"id": "incline", "name": "Incline dumbbells", "startKg": 32.5},
    {"id": "ohp", "name": "OHP"}
  ]
}
```

Require a unique ID and name. The starting weight is optional. Don't require rep targets, number of sets, or 1RM percentages. To start, a plan loaded at build time from an easily replaceable file is enough.

Export remains open. I prefer JSON with a session identifier, a copy of exercise names and IDs, and arrays of sets. For sets, I propose `order` on the scale of the whole session, `weightKg`, `reps`, `detectedReps`, `startedAt`, and `endedAt`. Keep the reading and the result after correction separately. When there is no reading, save `null`. I propose storing the weight internally as an integer number of 1.25 kg steps.

Propose a simple way to extract data from the watch after a workout. I leave the API, FIT, backend, and a separate iOS app to be decided after a working prototype on the device.

## Where to start

1. Look at the prototype and check the SDK availability, the device profile, the button mapping, the memory limits, and the public sensor API. Verify whether the native rep counter is available for your own Watch App.
2. Implement a working flow from weight selection through saving and correction to review. Save the state locally after every approved change. Run it in the simulator if the tools are available.
3. **Automatic counting is the key feature.** The HTML simulates a rep every 2.1 s. In the watch release, do not generate reps from time. If the native counter is unavailable, isolate a detector that uses motion data. Prepare a diagnostic mode to compare its result with manual correction on a real watch. Also handle exercises in which the wrist barely moves.
4. Deliver the code, instructions for building and loading it onto my watch, and a short description of the tests performed. Clearly mark what you checked in the simulator and what requires the device. Start the implementation after a short plan.

## Acceptance test

Using only the buttons, record on the bench 80 kg × 8, correcting the detected 7 to 8. Then record 76.25 kg × 9. Skip the busy dumbbells, record in OHP 45 kg × 6, and return to the bench. Correct the first set to 81.25 kg × 8. Check that the next bench set has number 3, the previous results kept their order, and no duplicates were created. Restart the app, check the save, start a new session, and find the previous one in history.
