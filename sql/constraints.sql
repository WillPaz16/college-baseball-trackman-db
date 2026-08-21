ALTER TABLE MainTable ADD CONSTRAINT fk_main_ballflightid FOREIGN KEY (ballflightid) REFERENCES BallFlightData(ballflightid);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_battedballid FOREIGN KEY (battedballid) REFERENCES BattedBallData(battedballid);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_batter FOREIGN KEY (unique_batter_id) REFERENCES BatterInfo(unique_batter_id);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_catcherid FOREIGN KEY (catcherid) REFERENCES CatcherInfo(catcherid);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_gamestateid FOREIGN KEY (gamestateid) REFERENCES PlayInfo(gamestateid);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_gameuid FOREIGN KEY (gameuid) REFERENCES GameInfo(gameuid);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_pitcher FOREIGN KEY (unique_pitcher_id) REFERENCES PitcherInfo(unique_pitcher_id);
ALTER TABLE MainTable ADD CONSTRAINT fk_main_pitchtrajectoryid FOREIGN KEY (pitchtrajectoryid) REFERENCES PitchTrajectory(pitchtrajectoryid);
