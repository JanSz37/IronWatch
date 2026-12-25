# To do

- [ ] Make the import into Garmin Connect less manual. Now: cable, `./run.sh garmin`, import, delete the original.
- [ ] Finish `My exercises`. The page opens on an iPhone through Garmin Connect (not through Connect IQ). The list did not
      come back with `connectiq://oauth`. Find in the log which address in `source/Phone.mc` works and keep only that one.
      Plan B: type the name on the watch with TextPicker.
- [ ] Garmin names for own exercises, so that `./run.sh garmin` knows them. Now Garmin Connect asks for the exercise.
- [ ] Ask what to do when leaving during a workout: go back, save the activity, or discard it.
- [ ] Tune the rep counter on recorded sets (`./run.sh motion`), after 3 or 4 workouts.
- [ ] Switch for people who do not want a Garmin activity.
