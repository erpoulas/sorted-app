def load_level(path):
    with open(path) as level:
        return level.read().splitlines()
