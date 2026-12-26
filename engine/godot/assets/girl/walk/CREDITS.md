# Whose steps she walks in

people.walk and people.json (the calm and the springy walk, the run and the sprint) and jumps.walk and jumps.json (her jumps) are made from recordings of real people, turned to her bones and cut into tables by `tools/mocap/people_walk.py`.
These credits must also stand on the game's credits page.

- 100STYLE dataset by Ian Mason, Sebastian Starke and Taku Komura, 2022, https://doi.org/10.5281/zenodo.8127870, licence CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Changed: turned to her size and bones, cut, some strides repeated.
- The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
- hands.json (how her hands open and close round a thing) is made from KIN-MUS UJI by Nestor J. Jarque-Bou, Margarita Vergara, Joaquin L. Sancho-Bru,
  Veronica Gracia-Ibanez and Alba Roda-Sales, https://doi.org/10.5281/zenodo.3469380, licence CC BY 4.0. Changed: the middle of 22 people's hands
  in four kinds of hold, cut to 25 steps, by `tools/mocap/people_hands.py`.

`swim.json`: Quaternius, Universal Animation Library (quaternius.com), `Swim_Fwd_Loop` and `Swim_Idle_Loop`, animated by hand, CC0 1.0. Turned to her bones, fitted to her big head and thick
trousers, and given the ankle's whip in the kick (tools/mocap/people_swim.py).
