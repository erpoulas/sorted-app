# Homework 4: loops and functions

def count_vowels(word):
    total = 0
    for letter in word:
        if letter in 'aeiou':
            total += 1
    return total

for word in ['banana', 'rhythm', 'queue']:
    print(word, count_vowels(word))
