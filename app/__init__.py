"""The URL shortener.

What it does: turns a long address into a short one, sends visitors on, and counts clicks.

Read the files in this order:

    main.py      the web addresses the app answers, and what happens for each one
    config.py    every setting, and which lab uses it
    storage.py   saves and finds links, in Postgres or in DynamoDB
    cache.py     remembers popular links, so the database has less to do (from lab 3)
    clicks.py    counts clicks in memory and saves them in batches
    auth.py      decides who may create links
    instance.py  finds out which EC2 server the app is running on

The labs change only the settings. The one exception is lab 2h, where you change a line in main.py on
purpose, and the tests stop you.

About "async" and "await": much of the app's time is spent waiting for a database or a cache.
"await" means "while I wait for this, serve somebody else". That is how one small server
can handle many visitors at the same time.
"""
