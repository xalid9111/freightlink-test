/// Outside the browser there is no history swipe to steer.
void publishTabInfo({required bool root, required bool prev, required bool next}) {}

void registerTabStep(bool Function(int dir)? step) {}
