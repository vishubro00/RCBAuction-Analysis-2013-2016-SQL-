/* =====================================================================
   RCB IPL STRATEGY — STUDENT ANSWER TEMPLATE
   ===================================================================== */

USE ipl;


/* =====================================================================
   OBJECTIVE QUESTIONS
   ===================================================================== */

-- O1.
-- List the different dtypes of columns in table "ball_by_ball" (using
-- information schema)

use ipl;
select 
column_name,
data_type,
is_nullable,
column_key
from information_schema.columns
where table_name='ball_by_ball';

-- O2.
-- What is the total number of runs scored in 1st season by RCB (bonus: also
-- include the extra runs using the extra runs table)
SELECT SUM(COALESCE(b.Runs_Scored, 0))                                   AS bat_runs,
       SUM(COALESCE(e.Extra_Runs, 0))                                    AS extra_runs,
       SUM(COALESCE(b.Runs_Scored, 0)) + SUM(COALESCE(e.Extra_Runs, 0))  AS total_with_extras
FROM Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
JOIN Season  s ON s.Season_Id = m.Season_Id
LEFT JOIN Extra_Runs e ON  e.Match_Id  = b.Match_Id AND e.Over_Id    = b.Over_Id
                       AND e.Ball_Id   = b.Ball_Id  AND e.Innings_No = b.Innings_No
WHERE b.Team_Batting = 2
  AND b.Innings_No IN (1, 2)
  AND s.Season_Year = (SELECT MIN(s2.Season_Year)
                       FROM Season s2 JOIN Matches m2 ON m2.Season_Id = s2.Season_Id);

select * from matches;

-- O3.
-- How many players were more than the age of 25 during season 2014?
SELECT COUNT(DISTINCT p.Player_Id) AS players_over_25_in_2014
FROM Player p
JOIN Player_Match pm ON pm.Player_Id = p.Player_Id
JOIN Matches m       ON m.Match_Id  = pm.Match_Id
JOIN Season s        ON s.Season_Id = m.Season_Id
WHERE s.Season_Year = 2014
  AND TIMESTAMPDIFF(YEAR, p.DOB,
        (SELECT MIN(m2.Match_Date) FROM Matches m2
         JOIN Season s2 ON s2.Season_Id = m2.Season_Id WHERE s2.Season_Year = 2014)) > 25;



-- O4.
-- How many matches did RCB win in 2013?
SELECT COUNT(*) AS rcb_wins_2013
FROM Matches m
JOIN Season s ON s.Season_Id = m.Season_Id
WHERE s.Season_Year = 2013
  AND m.Match_Winner = 2;



-- O5.
-- List the top 10 players according to their strike rate in the last 4
-- seasons
SELECT p.Player_Name,
       SUM(b.Runs_Scored)                                  AS runs,
       COUNT(*)                                            AS balls_faced,
       ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2)     AS strike_rate
FROM Ball_by_Ball b
JOIN Matches m ON m.Match_Id  = b.Match_Id
JOIN Season  s ON s.Season_Id = m.Season_Id
JOIN Player  p ON p.Player_Id = b.Striker
LEFT JOIN Extra_Runs e ON  e.Match_Id = b.Match_Id AND e.Over_Id    = b.Over_Id
                       AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
WHERE b.Innings_No IN (1, 2)
  AND (e.Extra_Type_Id IS NULL OR e.Extra_Type_Id <> 2)          -- exclude wides
  AND s.Season_Year >= (SELECT MAX(s2.Season_Year) - 3
                        FROM Season s2 JOIN Matches m2 ON m2.Season_Id = s2.Season_Id)
GROUP BY p.Player_Id, p.Player_Name
HAVING COUNT(*) >= 200
ORDER BY strike_rate DESC
LIMIT 10;



-- O6.
-- What are the average runs scored by each batsman considering all the
-- seasons?
SELECT p.Player_Name,
       SUM(COALESCE(b.Runs_Scored, 0))                                AS total_runs,
       COUNT(DISTINCT b.Match_Id)                                     AS matches,
       ROUND(SUM(COALESCE(b.Runs_Scored, 0)) / COUNT(DISTINCT b.Match_Id), 2) AS avg_runs_per_match
FROM Ball_by_Ball b
JOIN Player p ON p.Player_Id = b.Striker
WHERE b.Innings_No IN (1, 2)
GROUP BY p.Player_Id, p.Player_Name
ORDER BY avg_runs_per_match DESC;



-- O7.
-- What are the average wickets taken by each bowler considering all the
-- seasons?
SELECT p.Player_Name,
       w.wkts                                                 AS total_wickets,
       bw.matches                                             AS matches,
       ROUND(w.wkts / bw.matches, 2)                          AS avg_wickets_per_match
FROM (SELECT Bowler, COUNT(DISTINCT Match_Id) AS matches
      FROM Ball_by_Ball WHERE Innings_No IN (1, 2) GROUP BY Bowler) bw
JOIN Player p ON p.Player_Id = bw.Bowler
JOIN (SELECT b.Bowler, COUNT(*) AS wkts
           FROM Wicket_Taken wt
           JOIN Ball_by_Ball b ON  b.Match_Id = wt.Match_Id AND b.Over_Id    = wt.Over_Id
                               AND b.Ball_Id  = wt.Ball_Id  AND b.Innings_No = wt.Innings_No
           WHERE wt.Kind_Out NOT IN (3, 5, 9) AND wt.Innings_No IN (1, 2)
           GROUP BY b.Bowler) w ON w.Bowler = bw.Bowler
ORDER BY avg_wickets_per_match DESC;



-- O8.
-- List all the players who have average runs scored greater than the overall
-- average and who have taken wickets greater than the overall average
WITH bat AS (
  SELECT Striker AS Player_Id,
         SUM(COALESCE(Runs_Scored,0)) / COUNT(DISTINCT Match_Id) AS avg_runs
  FROM Ball_by_Ball WHERE Innings_No IN (1,2) GROUP BY Striker),
bowl AS (
  SELECT bw.Bowler AS Player_Id, w.wkts / bw.matches AS avg_wkts
  FROM (SELECT Bowler, COUNT(DISTINCT Match_Id) AS matches FROM Ball_by_Ball WHERE Innings_No IN (1,2) GROUP BY Bowler) bw
  JOIN (SELECT b.Bowler, COUNT(*) AS wkts
             FROM Wicket_Taken wt
             JOIN Ball_by_Ball b ON b.Match_Id=wt.Match_Id AND b.Over_Id=wt.Over_Id
                               AND b.Ball_Id=wt.Ball_Id AND b.Innings_No=wt.Innings_No
             WHERE wt.Kind_Out NOT IN (3,5,9) AND wt.Innings_No IN (1,2) GROUP BY b.Bowler) w ON w.Bowler = bw.Bowler)
SELECT p.Player_Name,
       ROUND(bat.avg_runs, 2) AS avg_runs,
       ROUND(bowl.avg_wkts, 2) AS avg_wkts
FROM bat
JOIN bowl ON bowl.Player_Id = bat.Player_Id
JOIN Player p ON p.Player_Id = bat.Player_Id
WHERE bat.avg_runs  > (SELECT AVG(avg_runs) FROM bat)
  AND bowl.avg_wkts > (SELECT AVG(avg_wkts) FROM bowl)
ORDER BY bat.avg_runs DESC;



-- O9.
-- Create a table rcb_record table that shows the wins and losses of RCB in an
-- individual venue.
DROP TABLE IF EXISTS rcb_record;
CREATE TABLE rcb_record AS
SELECT v.Venue_Id,
       v.Venue_Name,
       SUM(m.Match_Winner = 2)                          AS wins,
       SUM(m.Match_Winner IS NOT NULL AND m.Match_Winner <> 2) AS losses
FROM Matches m
JOIN Venue v ON v.Venue_Id = m.Venue_Id
WHERE 2 IN (m.Team_1, m.Team_2)
GROUP BY v.Venue_Id, v.Venue_Name;
SELECT * FROM rcb_record ORDER BY wins DESC, losses ASC;



-- O10.
-- What is the impact of bowling style on wickets taken?
SELECT bs.Bowling_skill          AS bowling_style,
       COUNT(*)                  AS total_wickets,
       COUNT(DISTINCT b.Bowler)  AS num_bowlers,
       ROUND(COUNT(*) / COUNT(DISTINCT b.Bowler), 2) AS wickets_per_bowler
FROM Wicket_Taken wt
JOIN Ball_by_Ball b ON b.Match_Id = wt.Match_Id AND b.Over_Id = wt.Over_Id
                   AND b.Ball_Id  = wt.Ball_Id  AND b.Innings_No = wt.Innings_No
JOIN Player p        ON p.Player_Id    = b.Bowler
JOIN Bowling_Style bs ON bs.Bowling_Id = p.Bowling_skill
WHERE wt.Kind_Out NOT IN (3, 5, 9) AND wt.Innings_No IN (1, 2)
GROUP BY bs.Bowling_Id, bs.Bowling_skill
ORDER BY total_wickets DESC;



-- O11.
-- Write the SQL query to provide a status of whether the performance of the
-- team is better than the previous year's performance on the basis of the
-- number of runs scored by the team in the season and the number of
-- wickets taken
WITH season_runs AS (
  SELECT s.Season_Year,
         SUM(COALESCE(b.Runs_Scored,0)) + SUM(COALESCE(e.Extra_Runs,0)) AS runs
  FROM Ball_by_Ball b
  JOIN Matches m ON m.Match_Id = b.Match_Id
  JOIN Season  s ON s.Season_Id = m.Season_Id
  LEFT JOIN Extra_Runs e ON e.Match_Id=b.Match_Id AND e.Over_Id=b.Over_Id
                        AND e.Ball_Id=b.Ball_Id AND e.Innings_No=b.Innings_No
  WHERE b.Team_Batting = 2 AND b.Innings_No IN (1,2)
  GROUP BY s.Season_Year),
season_wkts AS (
  SELECT s.Season_Year, COUNT(*) AS wkts
  FROM Wicket_Taken wt
  JOIN Ball_by_Ball b ON b.Match_Id=wt.Match_Id AND b.Over_Id=wt.Over_Id
                     AND b.Ball_Id=wt.Ball_Id AND b.Innings_No=wt.Innings_No
  JOIN Matches m ON m.Match_Id = b.Match_Id
  JOIN Season  s ON s.Season_Id = m.Season_Id
  WHERE b.Team_Bowling = 2 AND b.Innings_No IN (1,2) AND wt.Kind_Out <> 5
  GROUP BY s.Season_Year),
x AS (
  SELECT r.Season_Year, r.runs, w.wkts,
         r.runs - LAG(r.runs) OVER (ORDER BY r.Season_Year) AS runs_vs_prev,
         w.wkts - LAG(w.wkts) OVER (ORDER BY r.Season_Year) AS wkts_vs_prev
  FROM season_runs r JOIN season_wkts w USING (Season_Year))
SELECT Season_Year, runs, wkts, runs_vs_prev, wkts_vs_prev,
       CASE WHEN runs_vs_prev IS NULL THEN 'Baseline (first season)'
            WHEN runs_vs_prev > 0 AND wkts_vs_prev > 0 THEN 'Better'
            WHEN runs_vs_prev < 0 AND wkts_vs_prev < 0 THEN 'Worse'
            ELSE 'Mixed' END AS performance_status
FROM x ORDER BY Season_Year;



-- O12.
-- Can you derive more KPIs for the team strategy?
--
SELECT s.Season_Year,
       COUNT(*)                                     AS played,
       SUM(m.Match_Winner = 2)                      AS wins,
       ROUND(100 * SUM(m.Match_Winner = 2) / COUNT(*), 1) AS win_pct
FROM Matches m JOIN Season s ON s.Season_Id = m.Season_Id
WHERE 2 IN (m.Team_1, m.Team_2)
GROUP BY s.Season_Year ORDER BY s.Season_Year;
--
SELECT ROUND(100 * SUM(CASE WHEN Runs_Scored IN (4,6) THEN Runs_Scored ELSE 0 END)
                 / SUM(COALESCE(Runs_Scored,0)), 2) AS pct_runs_from_boundaries
FROM Ball_by_Ball
WHERE Team_Batting = 2 AND Innings_No IN (1,2);
--
SELECT p.Player_Name, SUM(COALESCE(b.Runs_Scored,0)) AS runs
FROM Ball_by_Ball b JOIN Player p ON p.Player_Id = b.Striker
WHERE b.Team_Batting = 2 AND b.Innings_No IN (1,2)
GROUP BY p.Player_Id, p.Player_Name
ORDER BY runs DESC LIMIT 5;

-- O13.
-- Using SQL, write a query to find out the average wickets taken by each
-- bowler in each venue. Also, rank bowlers within each venue based on their
-- average wickets.
WITH bv AS (
  SELECT m.Venue_Id, b.Bowler, COUNT(DISTINCT b.Match_Id) AS matches
  FROM Ball_by_Ball b JOIN Matches m ON m.Match_Id = b.Match_Id
  WHERE b.Innings_No IN (1,2)
  GROUP BY m.Venue_Id, b.Bowler),
wv AS (
  SELECT m.Venue_Id, b.Bowler, COUNT(*) AS wickets
  FROM Wicket_Taken wt
  JOIN Ball_by_Ball b ON b.Match_Id=wt.Match_Id AND b.Over_Id=wt.Over_Id
                     AND b.Ball_Id=wt.Ball_Id AND b.Innings_No=wt.Innings_No
  JOIN Matches m ON m.Match_Id = b.Match_Id
  WHERE wt.Kind_Out NOT IN (3,5,9) AND b.Innings_No IN (1,2)
  GROUP BY m.Venue_Id, b.Bowler)
SELECT v.Venue_Name, p.Player_Name,
       wv.wickets                                  AS wickets,
       ROUND(wv.wickets / bv.matches, 2)           AS avg_wickets,
       RANK() OVER (PARTITION BY v.Venue_Id
                    ORDER BY wv.wickets / bv.matches DESC,
                             wv.wickets DESC)       AS venue_rank
FROM bv
JOIN wv ON wv.Venue_Id = bv.Venue_Id AND wv.Bowler = bv.Bowler
JOIN Venue  v ON v.Venue_Id  = bv.Venue_Id
JOIN Player p ON p.Player_Id = bv.Bowler
ORDER BY v.Venue_Name, venue_rank, p.Player_Name;

-- O14.
-- Which of the given players have consistently performed well in past
-- seasons? (will you use any visualization to solve the problem)
WITH ps AS (
  SELECT b.Striker AS Player_Id, s.Season_Year, SUM(COALESCE(b.Runs_Scored,0)) AS runs
  FROM Ball_by_Ball b
  JOIN Matches m ON m.Match_Id = b.Match_Id
  JOIN Season  s ON s.Season_Id = m.Season_Id
  WHERE b.Innings_No IN (1,2)
  GROUP BY b.Striker, s.Season_Year)
SELECT p.Player_Name,
       COUNT(*)              AS seasons_played,
       ROUND(AVG(ps.runs),1) AS avg_runs_per_season,
       MIN(ps.runs)          AS worst_season,
       MAX(ps.runs)          AS best_season,
       ROUND(STDDEV_POP(ps.runs),1) AS runs_stddev
FROM ps JOIN Player p ON p.Player_Id = ps.Player_Id
GROUP BY p.Player_Id, p.Player_Name
HAVING COUNT(*) = (SELECT COUNT(DISTINCT s.Season_Year) FROM Season s JOIN Matches m ON m.Season_Id=s.Season_Id)
ORDER BY STDDEV_POP(ps.runs) / AVG(ps.runs) ASC;



-- O15.
-- Are there players whose performance is more suited to specific venues or
-- conditions? (how would you present this using charts?)
SELECT p.Player_Name, v.Venue_Name,
       SUM(b.Runs_Scored)                              AS runs,
       COUNT(*)                                        AS balls,
       ROUND(SUM(b.Runs_Scored) * 100.0 / COUNT(*), 2) AS strike_rate
FROM Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
JOIN Venue   v ON v.Venue_Id = m.Venue_Id
JOIN Player  p ON p.Player_Id = b.Striker
LEFT JOIN Extra_Runs e ON e.Match_Id=b.Match_Id AND e.Over_Id=b.Over_Id
                      AND e.Ball_Id=b.Ball_Id AND e.Innings_No=b.Innings_No
WHERE b.Innings_No IN (1,2)
  AND (e.Extra_Type_Id IS NULL OR e.Extra_Type_Id <> 2)
GROUP BY p.Player_Id, p.Player_Name, v.Venue_Id, v.Venue_Name
HAVING COUNT(*) >= 60
ORDER BY strike_rate DESC
LIMIT 25;




/* =====================================================================
   SUBJECTIVE QUESTIONS
   ===================================================================== */

-- S1.
-- How does the toss decision affect the result of the match? (which
-- visualizations could be used to present your answer better) And is the
-- impact limited to only specific venues?
CREATE OR REPLACE VIEW v_ball AS
SELECT b.Match_Id, b.Innings_No, b.Over_Id, b.Ball_Id,
       b.Team_Batting, b.Team_Bowling, b.Striker, b.Non_Striker, b.Bowler,
       COALESCE(b.Runs_Scored, 0)                          AS bat_runs,
       COALESCE(e.Extra_Runs, 0)                           AS extra_runs,
       COALESCE(e.Extra_Type_Id, 0)                        AS extra_type,
       (COALESCE(e.Extra_Type_Id, 0) <> 2)                 AS faced,       -- ball faced by batsman (not a wide)
       (COALESCE(e.Extra_Type_Id, 0) NOT IN (2, 4))        AS legal,       -- legal delivery (not wide / no-ball)
       w.Kind_Out, w.Player_Out,
       (w.Kind_Out IN (1, 2, 4, 6, 7, 8))                  AS bowler_wkt,  -- dismissal credited to bowler
       m.Season_Id, s.Season_Year, m.Venue_Id,
       CASE WHEN b.Over_Id <= 6 THEN 'Powerplay (1-6)'
            WHEN b.Over_Id <= 15 THEN 'Middle (7-15)'
            ELSE 'Death (16-20)' END                       AS phase
FROM Ball_by_Ball b
JOIN Matches m ON m.Match_Id  = b.Match_Id
JOIN Season  s ON s.Season_Id = m.Season_Id
LEFT JOIN Extra_Runs   e ON e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id AND e.Ball_Id = b.Ball_Id AND e.Innings_No = b.Innings_No
LEFT JOIN Wicket_Taken w ON w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id AND w.Ball_Id = b.Ball_Id AND w.Innings_No = b.Innings_No
WHERE b.Innings_No IN (1, 2);

SELECT td.Toss_Name AS toss_decision,
       COUNT(*)                                             AS matches,
       SUM(m.Toss_Winner = m.Match_Winner)                  AS toss_winner_won,
       ROUND(100 * SUM(m.Toss_Winner = m.Match_Winner) / COUNT(*), 1) AS toss_winner_win_pct
FROM Matches m JOIN Toss_Decision td ON td.Toss_Id = m.Toss_Decide
WHERE m.Match_Winner IS NOT NULL
GROUP BY td.Toss_Name
UNION ALL
SELECT 'ALL', COUNT(*), SUM(Toss_Winner = Match_Winner),
       ROUND(100 * SUM(Toss_Winner = Match_Winner) / COUNT(*), 1)
FROM Matches WHERE Match_Winner IS NOT NULL;

-- who wins more: team batting first or chasing?
SELECT s.Season_Year,
       COUNT(*) AS matches,
       SUM(m.Match_Winner = bf.bat_first_team)                    AS bat_first_wins,
       ROUND(100 * SUM(m.Match_Winner = bf.bat_first_team) / COUNT(*), 1) AS bat_first_win_pct,
       ROUND(100 * SUM(m.Toss_Decide = 1) / COUNT(*), 1)          AS pct_toss_winners_choosing_field
FROM Matches m
JOIN Season s ON s.Season_Id = m.Season_Id
JOIN (SELECT Match_Id,
             CASE WHEN Toss_Decide = 2 THEN Toss_Winner ELSE Team_1 + Team_2 - Toss_Winner END AS bat_first_team
      FROM Matches) bf ON bf.Match_Id = m.Match_Id
WHERE m.Match_Winner IS NOT NULL
GROUP BY s.Season_Year ORDER BY s.Season_Year;


-- venue-level toss impact (venues with >= 8 completed matches)
SELECT v.Venue_Name,
       COUNT(*)                                                         AS matches,
       SUM(m.Toss_Winner = m.Match_Winner)                              AS toss_winner_won,
       ROUND(100 * SUM(m.Toss_Winner = m.Match_Winner) / COUNT(*), 1)   AS toss_winner_win_pct,
       ROUND(100 * SUM(m.Toss_Decide = 1) / COUNT(*), 1)                AS pct_choose_field,
       ROUND(100 * SUM(m.Match_Winner = bf.bat_first_team) / COUNT(*), 1) AS bat_first_win_pct,
       ROUND(100 * SUM(m.Toss_Winner = m.Match_Winner AND m.Toss_Decide = 1) / NULLIF(SUM(m.Toss_Decide = 1), 0), 1) AS win_pct_when_fielding_first
FROM Matches m
JOIN Venue v ON v.Venue_Id = m.Venue_Id
JOIN (SELECT Match_Id,
             CASE WHEN Toss_Decide = 2 THEN Toss_Winner ELSE Team_1 + Team_2 - Toss_Winner END AS bat_first_team
      FROM Matches) bf ON bf.Match_Id = m.Match_Id
WHERE m.Match_Winner IS NOT NULL
GROUP BY v.Venue_Id, v.Venue_Name
HAVING COUNT(*) >= 8
ORDER BY toss_winner_win_pct DESC;

SELECT CASE WHEN m.Toss_Winner = 2 THEN 'RCB won toss' ELSE 'RCB lost toss' END AS toss,
       CASE WHEN m.Toss_Winner = 2 THEN td.Toss_Name ELSE 'n/a' END AS decision,
       COUNT(*) AS matches, SUM(m.Match_Winner = 2) AS rcb_wins,
       ROUND(100 * SUM(m.Match_Winner = 2) / COUNT(*), 1) AS rcb_win_pct
FROM Matches m JOIN Toss_Decision td ON td.Toss_Id = m.Toss_Decide
WHERE 2 IN (m.Team_1, m.Team_2) AND m.Match_Winner IS NOT NULL
GROUP BY 1, 2 ORDER BY 1, 2;



-- S2.
-- Suggest some of the players who would be best fit for the team.

CREATE OR REPLACE VIEW v_bat_features AS
SELECT p.Player_Id, p.Player_Name, c.Country_Name, p.DOB,
       COUNT(DISTINCT v.Match_Id)                                   AS matches,
       SUM(v.bat_runs)                                              AS runs,
       SUM(v.faced)                                                 AS balls,
       COALESCE(o.outs, 0)                                          AS outs,
       ROUND(SUM(v.bat_runs) / NULLIF(o.outs, 0), 2)                AS bat_avg,
       ROUND(100 * SUM(v.bat_runs) / SUM(v.faced), 2)               AS strike_rate,
       ROUND(SUM(v.bat_runs) / COUNT(DISTINCT v.Match_Id), 2)       AS runs_per_match,
       ROUND(100 * SUM(CASE WHEN v.bat_runs IN (4, 6) THEN v.bat_runs ELSE 0 END) / SUM(v.bat_runs), 1) AS boundary_run_pct,
       ROUND(100 * SUM(v.faced AND v.bat_runs = 0) / SUM(v.faced), 1)  AS dot_ball_pct,
       SUM(v.bat_runs = 6)                                          AS sixes,
       ROUND(100 * SUM(CASE WHEN v.phase = 'Death (16-20)' THEN v.bat_runs ELSE 0 END)
                 / NULLIF(SUM(CASE WHEN v.phase = 'Death (16-20)' THEN v.faced ELSE 0 END), 0), 1) AS death_sr
FROM v_ball v
JOIN Player  p ON p.Player_Id = v.Striker
JOIN Country c ON c.Country_Id = p.Country_Name
LEFT JOIN (SELECT Player_Out, COUNT(*) AS outs FROM v_ball WHERE Kind_Out IS NOT NULL AND Kind_Out <> 5
           GROUP BY Player_Out) o ON o.Player_Out = p.Player_Id
GROUP BY p.Player_Id, p.Player_Name, c.Country_Name, p.DOB, o.outs
HAVING SUM(v.faced) >= 100;
 
CREATE OR REPLACE VIEW v_bowl_features AS
SELECT p.Player_Id, p.Player_Name, c.Country_Name, bs.Bowling_skill, p.DOB,
       COUNT(DISTINCT v.Match_Id)                                  AS matches,
       SUM(v.legal)                                                AS legal_balls,
       SUM(v.bat_runs + CASE WHEN v.extra_type IN (2, 4) THEN v.extra_runs ELSE 0 END) AS runs_conceded,
       SUM(COALESCE(v.bowler_wkt, 0))                              AS wickets,
       ROUND(6 * SUM(v.bat_runs + CASE WHEN v.extra_type IN (2, 4) THEN v.extra_runs ELSE 0 END) / SUM(v.legal), 2) AS economy,
       ROUND(SUM(COALESCE(v.bowler_wkt, 0)) / COUNT(DISTINCT v.Match_Id), 2) AS wkts_per_match,
       ROUND(SUM(v.legal) / NULLIF(SUM(COALESCE(v.bowler_wkt, 0)), 0), 1)    AS bowling_sr,
       ROUND(100 * SUM(v.legal AND v.bat_runs = 0 AND v.extra_runs = 0) / SUM(v.legal), 1) AS dot_ball_pct,
       ROUND(6 * SUM(CASE WHEN v.phase = 'Death (16-20)' THEN v.bat_runs + CASE WHEN v.extra_type IN (2,4) THEN v.extra_runs ELSE 0 END ELSE 0 END)
               / NULLIF(SUM(CASE WHEN v.phase = 'Death (16-20)' THEN v.legal ELSE 0 END), 0), 2) AS death_economy,
       SUM(CASE WHEN v.phase = 'Death (16-20)' THEN v.legal ELSE 0 END) AS death_balls
FROM v_ball v
JOIN Player p  ON p.Player_Id = v.Bowler
JOIN Country c ON c.Country_Id = p.Country_Name
LEFT JOIN Bowling_Style bs ON bs.Bowling_Id = p.Bowling_skill
GROUP BY p.Player_Id, p.Player_Name, c.Country_Name, bs.Bowling_skill, p.DOB
HAVING SUM(v.legal) >= 120;

-- batting index (qualification: >= 300 balls faced, 2013-16); weights: avg 35%, strike rate 35%, runs/match 30%
SELECT Player_Name, Country_Name, matches, runs, bat_avg, strike_rate, runs_per_match, boundary_run_pct, dot_ball_pct, death_sr,
       ROUND(100 * (0.35 * PERCENT_RANK() OVER (ORDER BY bat_avg)
                  + 0.35 * PERCENT_RANK() OVER (ORDER BY strike_rate)
                  + 0.30 * PERCENT_RANK() OVER (ORDER BY runs_per_match)), 1) AS batting_index
FROM v_bat_features WHERE balls >= 300
ORDER BY batting_index DESC;

-- bowling index (qualification: >= 240 legal balls); weights: economy 35%, wickets/match 35%, dot-ball % 30%
SELECT Player_Name, Country_Name, Bowling_skill, matches, legal_balls, wickets, economy, wkts_per_match, bowling_sr, dot_ball_pct, death_economy, death_balls,
       ROUND(100 * (0.35 * PERCENT_RANK() OVER (ORDER BY economy DESC)
                  + 0.35 * PERCENT_RANK() OVER (ORDER BY wkts_per_match)
                  + 0.30 * PERCENT_RANK() OVER (ORDER BY dot_ball_pct)), 1) AS bowling_index
FROM v_bowl_features WHERE legal_balls >= 240
ORDER BY bowling_index DESC;


-- S3.
-- What are some of the parameters that should be focused on while selecting
-- the players?

-- one row per (match, batting team) : what the batting side did and whether it won
SELECT v.Match_Id, v.Innings_No, v.Team_Batting AS team, v.Season_Year, v.Venue_Id,
       (m.Match_Winner = v.Team_Batting)                                              AS won,
       SUM(v.bat_runs + v.extra_runs)                                                 AS runs,
       SUM(CASE WHEN v.Kind_Out IS NOT NULL THEN 1 ELSE 0 END)                        AS wkts_lost,
       SUM(v.bat_runs IN (4,6))                                                       AS boundaries,
       SUM(v.bat_runs = 6)                                                            AS sixes,
       SUM(v.faced AND v.bat_runs = 0)                                                AS dots,
       SUM(v.faced)                                                                   AS balls,
       SUM(CASE WHEN v.phase = 'Powerplay (1-6)' THEN v.bat_runs + v.extra_runs ELSE 0 END) AS pp_runs,
       SUM(CASE WHEN v.phase = 'Death (16-20)'   THEN v.bat_runs + v.extra_runs ELSE 0 END) AS death_runs,
       SUM(CASE WHEN v.phase = 'Powerplay (1-6)' AND v.Kind_Out IS NOT NULL THEN 1 ELSE 0 END) AS pp_wkts_lost
FROM v_ball v JOIN Matches m ON m.Match_Id = v.Match_Id
WHERE m.Match_Winner IS NOT NULL
GROUP BY v.Match_Id, v.Innings_No, v.Team_Batting, v.Season_Year, v.Venue_Id, m.Match_Winner;


-- S4.
-- Which players offer versatility in their skills and can contribute
-- effectively with both bat and ball? (can you visualize the data for the
-- same)
-- genuine all-rounders: >= 150 balls faced AND >= 120 legal balls bowled (2013-16); each metric percent-ranked inside this pool
SELECT b.Player_Name, b.Country_Name, b.matches, b.runs, b.runs_per_match, b.strike_rate, w.wickets, w.wkts_per_match, w.economy,
       ROUND(100 * (0.25 * PERCENT_RANK() OVER (ORDER BY b.runs_per_match)
                  + 0.25 * PERCENT_RANK() OVER (ORDER BY b.strike_rate)
                  + 0.25 * PERCENT_RANK() OVER (ORDER BY w.wkts_per_match)
                  + 0.25 * PERCENT_RANK() OVER (ORDER BY w.economy DESC)), 1) AS allrounder_index
FROM v_bat_features b JOIN v_bowl_features w ON w.Player_Id = b.Player_Id
WHERE b.balls >= 150 AND w.legal_balls >= 120
ORDER BY allrounder_index DESC;



-- S5.
-- Are there players whose presence positively influences the morale and
-- performance of the team? (justify your answer using visualization)
-- RCB win% in matches a player was in the XI vs. matches he was not (completed matches only)
WITH rcb AS (
  SELECT m.Match_Id, (m.Match_Winner = 2) AS won
  FROM Matches m WHERE 2 IN (m.Team_1, m.Team_2) AND m.Match_Winner IS NOT NULL),
tot AS (SELECT COUNT(*) AS n, SUM(won) AS w FROM rcb),
pl AS (
  SELECT p.Player_Id, p.Player_Name,
         COUNT(*) AS matches_with, SUM(r.won) AS wins_with,
         SUM(m.Man_of_the_Match = p.Player_Id) AS man_of_match_awards
  FROM Player_Match pm
  JOIN rcb r ON r.Match_Id = pm.Match_Id
  JOIN Matches m ON m.Match_Id = pm.Match_Id
  JOIN Player p ON p.Player_Id = pm.Player_Id
  WHERE pm.Team_Id = 2
  GROUP BY p.Player_Id, p.Player_Name HAVING COUNT(*) >= 10)
SELECT pl.Player_Name, pl.matches_with, pl.wins_with,
       ROUND(100 * pl.wins_with / pl.matches_with, 1)                            AS win_pct_with,
       tot.n - pl.matches_with                                                   AS matches_without,
       tot.w - pl.wins_with                                                      AS wins_without,
       ROUND(100 * (tot.w - pl.wins_with) / NULLIF(tot.n - pl.matches_with, 0), 1) AS win_pct_without,
       pl.man_of_match_awards
FROM pl CROSS JOIN tot
ORDER BY (100 * pl.wins_with / pl.matches_with) - COALESCE(100 * (tot.w - pl.wins_with) / NULLIF(tot.n - pl.matches_with, 0), 0) DESC;



-- S6.
-- What would you suggest to RCB before going to the mega auction?
-- batting run rate and bowling economy by phase: RCB vs rest of league, per season
SELECT Season_Year, phase,
       CASE WHEN Team_Batting = 2 THEN 'RCB' ELSE 'Others' END AS bat_side,
       SUM(bat_runs + extra_runs) AS runs, SUM(legal) AS legal_balls,
       SUM(Kind_Out IS NOT NULL AND Kind_Out <> 5) AS wkts
FROM v_ball GROUP BY Season_Year, phase, bat_side;

SELECT Season_Year, phase,
       CASE WHEN Team_Bowling = 2 THEN 'RCB' ELSE 'Others' END AS bowl_side,
       SUM(bat_runs + extra_runs - CASE WHEN extra_type IN (1,3) THEN extra_runs ELSE 0 END) AS runs_conceded,
       SUM(legal) AS legal_balls,
       SUM(Kind_Out IS NOT NULL AND Kind_Out <> 5) AS wkts
FROM v_ball GROUP BY Season_Year, phase, bowl_side;

SELECT p.Player_Name, SUM(v.bat_runs) AS runs,
       ROUND(100 * SUM(v.bat_runs) / (SELECT SUM(bat_runs) FROM v_ball WHERE Team_Batting = 2), 1) AS share_pct
FROM v_ball v JOIN Player p ON p.Player_Id = v.Striker
WHERE v.Team_Batting = 2 GROUP BY p.Player_Id, p.Player_Name ORDER BY runs DESC LIMIT 12;



-- S7.
-- What do you think could be the factors contributing to the high-scoring
-- matches and the impact on viewership and team strategies
-- 'high-scoring' = 350+ combined runs in the match; compare what is different about those matches
WITH mt AS (
  SELECT Match_Id,
         SUM(bat_runs + extra_runs) AS total_runs,
         SUM(bat_runs = 6) AS sixes, SUM(bat_runs = 4) AS fours,
         SUM(Kind_Out IS NOT NULL AND Kind_Out <> 5) AS wkts,
         SUM(CASE WHEN phase = 'Powerplay (1-6)' THEN bat_runs + extra_runs ELSE 0 END) AS pp_runs,
         SUM(CASE WHEN phase = 'Death (16-20)'   THEN bat_runs + extra_runs ELSE 0 END) AS death_runs
  FROM v_ball GROUP BY Match_Id)
SELECT CASE WHEN total_runs >= 350 THEN 'High-scoring (350+)' ELSE 'Other matches' END AS match_type,
       COUNT(*) AS matches,
       ROUND(AVG(total_runs), 1) AS avg_total, ROUND(AVG(sixes), 1) AS sixes, ROUND(AVG(fours), 1) AS fours,
       ROUND(AVG(wkts), 1) AS wickets, ROUND(AVG(pp_runs), 1) AS pp_runs, ROUND(AVG(death_runs), 1) AS death_runs
FROM mt GROUP BY match_type;

-- scoring environment by venue (>= 8 matches): average 1st-innings score, sixes per match, share of matches with 350+ combined runs
WITH mt AS (
  SELECT Match_Id, Venue_Id,
         SUM(bat_runs + extra_runs) AS total_runs,
         SUM(CASE WHEN Innings_No = 1 THEN bat_runs + extra_runs ELSE 0 END) AS inn1,
         SUM(bat_runs = 6) AS sixes
  FROM v_ball GROUP BY Match_Id, Venue_Id)
SELECT ven.Venue_Name, COUNT(*) AS matches,
       ROUND(AVG(inn1), 1)                       AS avg_1st_innings,
       ROUND(AVG(sixes), 1)                      AS sixes_per_match,
       ROUND(100 * AVG(total_runs >= 350), 1)    AS pct_matches_350_plus
FROM mt JOIN Venue ven ON ven.Venue_Id = mt.Venue_Id
GROUP BY ven.Venue_Id, ven.Venue_Name HAVING COUNT(*) >= 8
ORDER BY avg_1st_innings DESC;

SELECT Season_Year, COUNT(DISTINCT Match_Id) AS matches,
       ROUND(SUM(bat_runs + extra_runs) / COUNT(DISTINCT Match_Id) / 2, 1) AS avg_innings_score,
       ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2) AS run_rate,
       ROUND(SUM(bat_runs = 6) / COUNT(DISTINCT Match_Id), 1) AS sixes_per_match
FROM v_ball GROUP BY Season_Year ORDER BY Season_Year;



-- S8.
-- Analyze the impact of home-ground advantage on team performance and
-- identify strategies to maximize this advantage for RCB.

-- each franchise's home ground(s) -> home vs away win %
WITH home(Team_Id, Venue_Id) AS (
  SELECT 1,5 UNION ALL SELECT 2,1 UNION ALL SELECT 3,8 UNION ALL SELECT 4,2 UNION ALL SELECT 4,33
  UNION ALL SELECT 5,6 UNION ALL SELECT 6,3 UNION ALL SELECT 7,4 UNION ALL SELECT 11,7),
tm AS (
  SELECT m.Match_Id, t.Team_Id, (m.Match_Winner = t.Team_Id) AS won,
         EXISTS (SELECT 1 FROM home h WHERE h.Team_Id = t.Team_Id AND h.Venue_Id = m.Venue_Id) AS is_home
  FROM Matches m JOIN Team t ON t.Team_Id IN (m.Team_1, m.Team_2)
  WHERE m.Match_Winner IS NOT NULL AND t.Team_Id IN (SELECT Team_Id FROM home))
SELECT t.Team_Name,
       SUM(is_home)                                      AS home_matches,
       ROUND(100 * SUM(CASE WHEN is_home = 1 THEN won END) / NULLIF(SUM(is_home), 0), 1) AS home_win_pct,
       SUM(1 - is_home)                                  AS away_matches,
       ROUND(100 * SUM(CASE WHEN is_home = 0 THEN won END) / NULLIF(SUM(1 - is_home), 0), 1) AS away_win_pct
FROM tm JOIN Team t ON t.Team_Id = tm.Team_Id
GROUP BY t.Team_Id, t.Team_Name
ORDER BY SUM(CASE WHEN is_home = 1 THEN won END) / NULLIF(SUM(is_home), 0) - SUM(CASE WHEN is_home = 0 THEN won END) / NULLIF(SUM(1 - is_home), 0) DESC;

-- Chinnaswamy vs all other venues: scoring environment
SELECT CASE WHEN Venue_Id = 1 THEN 'Chinnaswamy' ELSE 'Other venues' END AS ground,
       COUNT(DISTINCT Match_Id)                                          AS matches,
       ROUND(SUM(bat_runs + extra_runs) / COUNT(DISTINCT Match_Id) / 2, 1) AS avg_innings_score,
       ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2)             AS run_rate,
       ROUND(SUM(bat_runs = 6) / COUNT(DISTINCT Match_Id), 1)            AS sixes_per_match,
       ROUND(SUM(bat_runs = 4) / COUNT(DISTINCT Match_Id), 1)            AS fours_per_match,
       ROUND(SUM(Kind_Out IS NOT NULL AND Kind_Out <> 5) / COUNT(DISTINCT Match_Id), 1) AS wkts_per_match
FROM v_ball GROUP BY ground;

SELECT CASE WHEN Venue_Id = 1 THEN 'Home' ELSE 'Away' END AS location,
       'Batting' AS side,
       ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2) AS run_rate,
       ROUND(SUM(bat_runs = 6) / COUNT(DISTINCT Match_Id), 1) AS sixes_per_match
FROM v_ball WHERE Team_Batting = 2 GROUP BY location
UNION ALL
SELECT CASE WHEN Venue_Id = 1 THEN 'Home' ELSE 'Away' END AS location, 'Bowling',
       ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2),
       ROUND(SUM(Kind_Out IS NOT NULL AND Kind_Out <> 5) / COUNT(DISTINCT Match_Id), 1)
FROM v_ball WHERE Team_Bowling = 2 GROUP BY location;

-- batsmen with >= 150 balls at Chinnaswamy
SELECT p.Player_Name, SUM(v.bat_runs) AS runs, SUM(v.faced) AS balls,
       ROUND(100 * SUM(v.bat_runs) / SUM(v.faced), 1) AS strike_rate
FROM v_ball v JOIN Player p ON p.Player_Id = v.Striker
WHERE v.Venue_Id = 1 GROUP BY p.Player_Id, p.Player_Name HAVING SUM(v.faced) >= 150
ORDER BY strike_rate DESC LIMIT 10;

SELECT p.Player_Name, SUM(v.legal) AS balls,
       ROUND(6 * SUM(v.bat_runs + CASE WHEN v.extra_type IN (2,4) THEN v.extra_runs ELSE 0 END) / SUM(v.legal), 2) AS economy,
       SUM(COALESCE(v.bowler_wkt,0)) AS wickets
FROM v_ball v JOIN Player p ON p.Player_Id = v.Bowler
WHERE v.Venue_Id = 1 GROUP BY p.Player_Id, p.Player_Name HAVING SUM(v.legal) >= 90
ORDER BY economy ASC LIMIT 10;



-- S9.
-- Come up with a visual and analytical analysis of the RCB's past season's
-- performance and potential reasons for them not winning a trophy.

SELECT s.Season_Year,
       COUNT(DISTINCT m.Match_Id) AS played,
       SUM(m.Match_Winner = 2) AS wins,
       ROUND(100 * SUM(m.Match_Winner = 2) / COUNT(*), 1) AS win_pct,
       (SELECT ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2) FROM v_ball v WHERE v.Season_Year = s.Season_Year AND v.Team_Batting = 2) AS rcb_bat_rr,
       (SELECT ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2) FROM v_ball v WHERE v.Season_Year = s.Season_Year AND v.Team_Bowling = 2) AS rcb_runs_conceded_rr,
       (SELECT ROUND(6 * SUM(bat_runs + extra_runs) / SUM(legal), 2) FROM v_ball v WHERE v.Season_Year = s.Season_Year) AS league_rr
FROM Matches m JOIN Season s ON s.Season_Id = m.Season_Id
WHERE 2 IN (m.Team_1, m.Team_2) AND m.Match_Winner IS NOT NULL
GROUP BY s.Season_Id, s.Season_Year ORDER BY s.Season_Year;

SELECT s.Season_Year,
       CASE WHEN bf.bat_first_team = 2 THEN 'Batting first' ELSE 'Chasing' END AS role,
       COUNT(*) AS matches, SUM(m.Match_Winner = 2) AS wins,
       ROUND(100 * SUM(m.Match_Winner = 2) / COUNT(*), 1) AS win_pct
FROM Matches m JOIN Season s ON s.Season_Id = m.Season_Id
JOIN (SELECT Match_Id, CASE WHEN Toss_Decide = 2 THEN Toss_Winner ELSE Team_1 + Team_2 - Toss_Winner END AS bat_first_team
      FROM Matches) bf ON bf.Match_Id = m.Match_Id
WHERE 2 IN (m.Team_1, m.Team_2) AND m.Match_Winner IS NOT NULL
GROUP BY s.Season_Year, role ORDER BY s.Season_Year, role;

-- close matches: won/lost by <= 15 runs or <= 3 wickets
SELECT CASE WHEN m.Match_Winner = 2 THEN 'RCB won' ELSE 'RCB lost' END AS result,
       COUNT(*) AS close_matches
FROM Matches m
WHERE 2 IN (m.Team_1, m.Team_2) AND m.Match_Winner IS NOT NULL
  AND ((m.Win_Type = 1 AND m.Win_Margin <= 15) OR (m.Win_Type = 2 AND m.Win_Margin <= 3) OR m.Outcome_type = 3)
GROUP BY result;

SELECT t.Team_Name,
       SUM(m.Match_Winner = t.Team_Id) AS close_wins, COUNT(*) AS close_matches,
       ROUND(100 * SUM(m.Match_Winner = t.Team_Id) / COUNT(*), 1) AS close_win_pct
FROM Matches m JOIN Team t ON t.Team_Id IN (m.Team_1, m.Team_2)
WHERE m.Match_Winner IS NOT NULL
  AND ((m.Win_Type = 1 AND m.Win_Margin <= 15) OR (m.Win_Type = 2 AND m.Win_Margin <= 3) OR m.Outcome_type = 3)
GROUP BY t.Team_Id, t.Team_Name HAVING COUNT(*) >= 10 ORDER BY close_win_pct DESC;

-- last 4 matches of each season (playoff stage proxy: dataset has no stage flag) and RCB's involvement
SELECT s.Season_Year, m.Match_Id, m.Match_Date, t1.Team_Name AS team_1, t2.Team_Name AS team_2,
       tw.Team_Name AS winner
FROM Matches m JOIN Season s ON s.Season_Id = m.Season_Id
JOIN Team t1 ON t1.Team_Id = m.Team_1 JOIN Team t2 ON t2.Team_Id = m.Team_2
LEFT JOIN Team tw ON tw.Team_Id = m.Match_Winner
WHERE m.Match_Id IN (SELECT Match_Id FROM (
        SELECT Match_Id, ROW_NUMBER() OVER (PARTITION BY Season_Id ORDER BY Match_Date DESC, Match_Id DESC) rn
        FROM Matches) z WHERE rn <= 4)
ORDER BY s.Season_Year, m.Match_Date, m.Match_Id;



-- S10.
-- How would you approach this problem, if the objective and subjective
-- questions weren't given?

-- Data audit: coverage, NULLs and referential integrity
SELECT 'Matches: rows / seasons / first / last' AS check_name,
       CONCAT(COUNT(*), ' / ', COUNT(DISTINCT Season_Id), ' / ',
              MIN(Match_Date), ' / ', MAX(Match_Date)) AS result
FROM Matches
UNION ALL
SELECT 'Matches: no winner (ties / no result)', COUNT(*)
FROM Matches WHERE Match_Winner IS NULL
UNION ALL
SELECT 'Players: rows / NULL DOB', CONCAT(COUNT(*), ' / ', SUM(DOB IS NULL))
FROM Player
UNION ALL
SELECT 'Ball_by_Ball: rows / NULL Runs_Scored',
       CONCAT(COUNT(*), ' / ', SUM(Runs_Scored IS NULL))
FROM Ball_by_Ball
UNION ALL
SELECT 'Matches with no ball data', COUNT(*)
FROM Matches m
WHERE NOT EXISTS (SELECT 1 FROM Ball_by_Ball b WHERE b.Match_Id = m.Match_Id)
UNION ALL
SELECT 'Ball_by_Ball orphan Match_Id', COUNT(*)
FROM Ball_by_Ball b
WHERE NOT EXISTS (SELECT 1 FROM Matches m WHERE m.Match_Id = b.Match_Id);




-- S11.
-- In the "Match" table, some entries in the "Opponent_Team" column are
-- incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils".
-- Write an SQL query to replace all occurrences of "Delhi_Capitals" with
-- "Delhi_Daredevils".

-- requested statement (for a Matches table that has an Opponent_Team text column)
SELECT COUNT(*) FROM Matches WHERE Opponent_Team = 'Delhi_Capitals';   -- preview
 
START TRANSACTION;
UPDATE Matches
SET    Opponent_Team = 'Delhi_Daredevils'
WHERE  Opponent_Team = 'Delhi_Capitals';
SELECT ROW_COUNT() AS rows_updated;
COMMIT;
 
-- equivalent check for the schema supplied (team names live in Team)
SELECT Team_Id, Team_Name FROM Team WHERE Team_Name LIKE 'Delhi%';


/* ===================================== END OF FILE ===================================== */
