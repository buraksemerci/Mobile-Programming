/// The two players of a match. `home` is whoever created the room.
enum Side {
  home,
  away;

  Side get other => this == home ? away : home;
}
