     1|#!/usr/bin/env python3
     2|import json
     3|import urllib.request
     4|
     5|# fxtwitter thread endpoint for user
     6|url = "https://api.fxtwitter.com/uBlorbV4"
     7|print(f"Checking user: uBlorbV4")
     8|
     9|try:
    10|    with urllib.request.urlopen(url, timeout=15) as response:
    11|        data = json.loads(response.read().decode())
    12|
    13|    user = data.get('user', {})
    14|    print(f"Name: {user.get('name')}")
    15|    print(f"Handle: {user.get('screen_name')}")
    16|    print(f"Tweets count: {user.get('tweets')}")
    17|    print(f"Followers: {user.get('followers')}")
    18|    print(f"Description: {user.get('description')}")
    19|    print(f"Joined: {user.get('joined')}")
    20|
    21|    # Save last known tweet count for comparison
    22|    last_tweets = user.get('tweets', 0)
    23|    print(f"\nLast known tweet count: {last_tweets}")
    24|
    25|    # If tweets > 0, get the timeline
    26|    if last_tweets > 0:
    27|        print("\n=== Fetching tweets ===")
    28|        timeline_url = f"https://api.fxtwitter.com/uBlorbV4/tweets"
    29|        with urllib.request.urlopen(timeline_url, timeout=15) as resp:
    30|            tweets_data = json.loads(resp.read().decode())
    31|            for t in tweets_data.get('tweets', [])[:3]:
    32|                print(f"\nTweet ID: {t.get('id')}")
    33|                print(f"Text: {t.get('text', '')}")
    34|                print(f"Time: {t.get('created_at')}")
    35|                print(f"Likes: {t.get('like_count', 0)}")
    36|    else:
    37|        print("\nNo tweets yet from this account.")
    38|
    39|except Exception as e:
    40|    print(f"Error: {e}")