# The Well-Architected Framework in these labs

AWS created the framework to help people judge a design in a consistent way. It has six pillars:

| Pillar | The question it asks |
|---|---|
| Operational excellence | Can we run it, see what it is doing, and change it safely? |
| Security | Are the data and systems protected? |
| Reliability | Does it keep working, and recover when something fails? |
| Performance efficiency | Does it use the right resources, and stay fast as demand grows? |
| Cost optimization | Are we paying only for what gives value? |
| Sustainability | Are we using as little energy and hardware as we can? |

## How our ratings work

| Rating | Meaning |
|---|---|
| **Weak** | A serious problem that we know about |
| **Fair** | The basics are there, with important gaps |
| **Good** | The main risks are handled |
| **Strong** | Little left to improve at this size |

We rate each design as if it were **a small public service**. A different need would change the ratings. AWS does not publish scores like these: a real review answers detailed questions and lists the risks it finds. You are expected to **disagree with some of ours**.

## The labs side by side

These ratings are for the finished design of each lab. What each one costs is in the [lab reading](README.md#compare-the-designs).

| Pillar | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 | Lab 6 |
|---|---|---|---|---|---|---|
| Operational excellence | Fair | Good | Good | Good | Good | Good |
| Security | Fair | Fair | Fair | Good | Good | Good |
| Reliability | Weak | Good | Good | Good | Good | Good |
| Performance efficiency | Weak | Fair | Good | Strong | Strong | Good |
| Cost optimization | Good | Fair | Fair | Weak | Good | Strong |
| Sustainability | Fair | Fair | Fair | Fair | Good | Strong |

## What the table shows

- **No design wins everywhere.** Lab 4 is strong on performance and weak on cost. Lab 1 is the reverse.
- **More services do not always mean higher ratings.** Lab 5 has fewer parts than lab 4 and rates as well or better in every pillar.
- **The cheapest design is not the fastest.** Lab 6 wins on cost, and gives up a little speed for the first visitor after a quiet time.
- **Operational excellence improves once, in lab 2, and then stays.** Terraform and a reviewed pipeline are worth more here than any AWS service. Every later lab gets the benefit for free.

## Try a real review

The **AWS Well-Architected Tool** in the console is free. Define one of your labs as a workload, answer the questions for one pillar, and compare the risks it finds with our notes.
