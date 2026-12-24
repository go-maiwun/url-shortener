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

## All five labs side by side

| Pillar | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 |
|---|---|---|---|---|---|
| Operational excellence | Weak | Fair | Fair | Fair | Fair |
| Security | Fair | Fair | Fair | Good | Good |
| Reliability | Weak | Good | Good | Good | Good |
| Performance efficiency | Weak | Fair | Good | Strong | Strong |
| Cost optimization | Good | Fair | Fair | Weak | Good |
| Sustainability | Fair | Fair | Fair | Fair | Good |

## Cost side by side

| | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 |
|---|---|---|---|---|---|
| **Per month, left on** | about $13 | about $117 | about $127 | about $183 | about $85 |
| **Per 3-hour class** | about $0.05 | about $0.45 | about $0.49 | about $0.74 | about $0.34 |

See the [price list](PRICES.md) for the assumptions.

## What the tables show

- **No design wins everywhere.** Lab 4 is strong on performance and weak on cost. Lab 1 is the reverse.
- **More services do not always mean higher ratings.** Lab 5 has fewer parts than lab 4 and rates as well or better in every pillar.
- **Operational excellence never gets past Fair.** You built everything by hand in the console, which is a good way to learn and a poor way to run a business. Describing your design in CloudFormation or Terraform is the natural next skill.

## Try a real review

The **AWS Well-Architected Tool** in the console is free. Define one of your labs as a workload, answer the questions for one pillar, and compare the risks it finds with our notes.
