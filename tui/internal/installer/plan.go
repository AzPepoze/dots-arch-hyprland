package installer

// bulkPredicate returns the selection rule for a bulk key (a, n, e or o).
func bulkPredicate(key string) (func(InstallItem) bool, bool) {
	switch key {
	case "a":
		return selectAll, true
	case "n":
		return selectNone, true
	case "e":
		return isEssential, true
	case "o":
		return isEssentialOrLaptop, true
	}
	return nil, false
}

func selectAll(InstallItem) bool { return true }

func selectNone(InstallItem) bool { return false }

func isEssential(item InstallItem) bool { return item.Type == ItemTypeEssential }

func isEssentialOrLaptop(item InstallItem) bool {
	return item.Type == ItemTypeEssential || item.Type == ItemTypeEssentialLaptop
}

// setSelected applies pred to every item in boxes.
func setSelected(boxes []GridBox, pred func(InstallItem) bool) {
	for b := range boxes {
		for i := range boxes[b].Items {
			boxes[b].Items[i].IsSelected = pred(boxes[b].Items[i])
		}
	}
}

// allItems flattens boxes into one list, in order.
func allItems(boxes []GridBox) []InstallItem {
	var items []InstallItem
	for _, box := range boxes {
		items = append(items, box.Items...)
	}
	return items
}

// selectedItems returns a new list with only the selected items.
func selectedItems(items []InstallItem) []InstallItem {
	var selected []InstallItem
	for _, item := range items {
		if item.IsSelected {
			selected = append(selected, item)
		}
	}
	return selected
}
