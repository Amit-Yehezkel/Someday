# Someday

<p align="center">
  <img src="screenshots/login-light.png" width="320">
</p>

Someday is an iOS application that helps groups of friends, couples, and families organize experiences they want to do together.

Instead of losing ideas in chat conversations, users can save them in a shared group, plan future activities, collaborate with other members in real time, receive reminders, and keep track of completed experiences.

The application was developed using **Swift**, **UIKit**, **Storyboard**, and **Firebase**, following the **MVC** architecture.

---

# Screenshots

## Login

The authentication screen supports both login and account creation using Firebase Authentication.

<table>
<tr>
<th>Light Mode</th>
<th>Dark Mode</th>
</tr>
<tr>
<td><img src="screenshots/login-light.png" width="280"></td>
<td><img src="screenshots/login-dark.png" width="280"></td>
</tr>
</table>

---

## My Groups

Users can create new groups, join existing groups using a unique invitation code, and access all of their shared groups.

<table>
<tr>
<th>Light Mode</th>
<th>Dark Mode</th>
</tr>
<tr>
<td><img src="screenshots/groups-light.png" width="280"></td>
<td><img src="screenshots/groups-dark.png" width="280"></td>
</tr>
</table>

---

## Group Experiences

Experiences are organized into three sections: **Unscheduled**, **Scheduled**, and **Completed**. Users can also filter the list by category.

<table>
<tr>
<th>Light Mode</th>
<th>Dark Mode</th>
</tr>
<tr>
<td><img src="screenshots/experiences-light.png" width="280"></td>
<td><img src="screenshots/experiences-dark.png" width="280"></td>
</tr>
</table>

---

## Add Experience

Users can create or edit experiences by selecting a category, configuring reminders, and setting an event date.

<table>
<tr>
<th>Light Mode</th>
<th>Dark Mode</th>
</tr>
<tr>
<td><img src="screenshots/add-experience-light.png" width="280"></td>
<td><img src="screenshots/add-experience-dark.png" width="280"></td>
</tr>
</table>

---

## Experience Details

The details screen displays the complete information about an experience, including reminders, notes, and available actions.

<table>
<tr>
<th>Light Mode</th>
<th>Dark Mode</th>
</tr>
<tr>
<td><img src="screenshots/details-light.png" width="280"></td>
<td><img src="screenshots/details-dark.png" width="280"></td>
</tr>
</table>

---

## Landscape Support

The application fully supports both portrait and landscape orientations using Auto Layout and Size Class Variations.

<p align="center">
  <img src="screenshots/experiences-landscape.png" width="700">
</p>

---

# Features

## Authentication

- Sign Up
- Login
- Logout
- Firebase Authentication
- Automatic session restoration

---

## Group Management

- Create new groups
- Join groups using a unique invitation code
- View all joined groups
- Real-time synchronization between all members
- Shared collaboration using Firebase Realtime Database

---

## Experience Management

Users can:

- Create experiences
- Edit experiences
- Delete experiences
- Mark experiences as completed
- Restore completed experiences

Each experience includes:

- Title
- Category
- Planning reminder
- Event date
- Event reminder
- Creation date
- Completion date

---

## Experience Status

Experiences are automatically organized into three sections:

- Unscheduled
- Scheduled
- Completed

The application determines the current status automatically according to the stored dates.

---

## Categories

The application supports the following categories:

- Food
- Trip & Nature
- Concert
- Activity
- Culture
- Workshop
- Vacation
- Sport
- Home Evening
- Other

Users can filter experiences by category.

---

## Shared Notes

Each experience contains a shared notes section where group members can:

- Add notes
- Edit their own notes
- Delete their own notes

All notes are synchronized in real time between all members.

---

## Local Notifications

The application supports local notifications for:

- Planning reminders
- Event reminders

Notifications are automatically scheduled according to the selected dates.

---

## Localization

The application fully supports:

- English
- Hebrew

All interface strings are managed using **Localizable.xcstrings**.

The application automatically adapts to both **Left-to-Right (LTR)** and **Right-to-Left (RTL)** layouts.

---

## Appearance

The application fully supports:

- Light Mode
- Dark Mode

using Apple's dynamic system colors.

---

## Orientation Support

The application supports both:

- Portrait
- Landscape

using Auto Layout and Size Class Variations to provide a consistent experience across different device orientations.

---

# Technologies

- Swift
- UIKit
- Storyboard
- Firebase Authentication
- Firebase Realtime Database
- UserNotifications
- Auto Layout
- MVC Architecture
- Localization
- SF Symbols

---

# Project Structure

```
Someday
│
├── Models
│   ├── Group.swift
│   ├── Experience.swift
│   └── ExperienceNote.swift
│
├── Services
│   ├── AuthenticationService.swift
│   ├── GroupService.swift
│   ├── ExperienceService.swift
│   ├── NoteService.swift
│   └── NotificationService.swift
│
├── ViewControllers
│   ├── LoginViewController.swift
│   ├── GroupsViewController.swift
│   ├── ExperiencesViewController.swift
│   ├── AddEditExperienceViewController.swift
│   └── ExperienceDetailsViewController.swift
│
├── Views
│   ├── GroupTableViewCell.swift
│   └── ExperienceTableViewCell.swift
│
├── Resources
│   ├── Assets.xcassets
│   ├── Localizable.xcstrings
│   └── LaunchScreen.storyboard
│
└── Supporting Files
```

---

# Firebase

Firebase is used for:

- User Authentication
- Shared group management
- Experience storage
- Shared notes storage
- Real-time synchronization between users

````
