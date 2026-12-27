"use strict";

var QoLCollection = {
	ID: "mod_qol_collection",
	Hooks: {},
	ActiveActionList: null,
	ActiveTacticalScreen: null,
	HideTurnOrderBar: true,
	CharacterRects: []
};

// Hardened-style multi-stop color interpolation (5% red -> 33% orange -> 66% yellow -> 95% green).
// Friendly-fire AOE targets use a distinct warning crimson.
QoLCollection.getHitchanceColor = function( _hitchance, _isAlly )
{
	if (_isAlly === true)
		return 'rgb(255, 70, 70)';

	var colors = [
		{ stop: 5,  r: 255, g: 30,  b: 0 },
		{ stop: 33, r: 255, g: 132, b: 0 },
		{ stop: 66, r: 255, g: 234, b: 0 },
		{ stop: 95, r: 50,  g: 200, b: 0 }
	];

	if (_hitchance <= colors[0].stop)
		return 'rgb(' + colors[0].r + ',' + colors[0].g + ',' + colors[0].b + ')';

	for (var i = 0; i < colors.length - 1; ++i)
	{
		var c1 = colors[i];
		var c2 = colors[i + 1];
		if (_hitchance >= c1.stop && _hitchance <= c2.stop)
		{
			var t = (_hitchance - c1.stop) / (c2.stop - c1.stop);
			var r = Math.round(c1.r + (c2.r - c1.r) * t);
			var g = Math.round(c1.g + (c2.g - c1.g) * t);
			var b = Math.round(c1.b + (c2.b - c1.b) * t);
			return 'rgb(' + r + ',' + g + ',' + b + ')';
		}
	}

	var last = colors[colors.length - 1];
	return 'rgb(' + last.r + ',' + last.g + ',' + last.b + ')';
};

QoLCollection.getTooltipModule = function()
{
	if (typeof Screens === 'undefined' || Screens.Tooltip === null || Screens.Tooltip === undefined || !Screens.Tooltip.isConnected())
		return null;

	return Screens.Tooltip.getModule('TooltipModule');
};

QoLCollection.hideTooltip = function()
{
	var tooltip = QoLCollection.getTooltipModule();
	if (tooltip !== null)
		tooltip.hideTooltip();
};

// Geometry & non-overlapping placement utilities
QoLCollection.Layout = {
	overlapArea: function( _a, _b, _pad )
	{
		var pad = _pad || 0;
		var x1 = Math.max(_a.left, _b.left - pad);
		var y1 = Math.max(_a.top, _b.top - pad);
		var x2 = Math.min(_a.left + _a.width, _b.left + _b.width + pad);
		var y2 = Math.min(_a.top + _a.height, _b.top + _b.height + pad);
		if (x2 <= x1 || y2 <= y1)
			return 0;
		return (x2 - x1) * (y2 - y1);
	},

	clampRect: function( _rect, _minX, _minY, _maxX, _maxY )
	{
		if (_rect.left < _minX)
			_rect.left = _minX;
		else if (_rect.left + _rect.width > _maxX)
			_rect.left = Math.max(_minX, _maxX - _rect.width);

		if (_rect.top < _minY)
			_rect.top = _minY;
		else if (_rect.top + _rect.height > _maxY)
			_rect.top = Math.max(_minY, _maxY - _rect.height);
	},

	// Move a tooltip rect so it does not overlap any visible ability menu rects (and avoids cursor/anchor).
	findNonOverlappingTooltipPos: function( _origRect, _anchorRect, _menuRects, _viewW, _viewH )
	{
		var pad = 8;
		var margin = 8;
		var w = _origRect.width;
		var h = _origRect.height;

		if (_menuRects === null || _menuRects.length === 0)
			return null;

		var totalArea = function( _left, _top )
		{
			var r = { left: _left, top: _top, width: w, height: h };
			var sum = 0;
			for (var i = 0; i < _menuRects.length; ++i)
			{
				sum += QoLCollection.Layout.overlapArea(r, _menuRects[i], pad);
			}
			return sum;
		};

		// Already clear of all ability menus
		if (totalArea(_origRect.left, _origRect.top) === 0)
			return null;

		var candidates = [];
		var addCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: w, height: h };
			QoLCollection.Layout.clampRect(r, margin, margin, _viewW - margin, _viewH - margin);
			candidates.push(r);
		};

		// Candidates around the anchor (hovered button or cursor point)
		if (_anchorRect !== null && _anchorRect !== undefined)
		{
			var aL = _anchorRect.left;
			var aT = _anchorRect.top;
			var aR = aL + _anchorRect.width;
			var aB = aT + _anchorRect.height;
			var aCx = aL + _anchorRect.width / 2;
			var aCy = aT + _anchorRect.height / 2;

			addCand(aCx - w / 2, aT - h - pad);
			addCand(aCx - w / 2, aB + pad);
			addCand(aR + pad, aCy - h / 2);
			addCand(aL - w - pad, aCy - h / 2);
			addCand(aR + pad, aT);
			addCand(aL - w - pad, aT);
			addCand(aR + pad, aB - h);
			addCand(aL - w - pad, aB - h);
		}

		// Candidates pushed cleanly past each blocking ability menu, plus past the union of overlapping menus
		var unionL = Infinity, unionT = Infinity, unionR = -Infinity, unionB = -Infinity;
		var hasBlocker = false;
		for (var i = 0; i < _menuRects.length; ++i)
		{
			var m = _menuRects[i];
			var mL = m.left;
			var mT = m.top;
			var mR = m.left + m.width;
			var mB = m.top + m.height;

			addCand(_origRect.left, mT - h - pad);
			addCand(_origRect.left, mB + pad);
			addCand(mR + pad, _origRect.top);
			addCand(mL - w - pad, _origRect.top);
			addCand(mR + pad, mT);
			addCand(mL - w - pad, mT);
			addCand(mR + pad, mB - h);
			addCand(mL - w - pad, mB - h);
			addCand(mL + m.width / 2 - w / 2, mT - h - pad);
			addCand(mL + m.width / 2 - w / 2, mB + pad);

			if (QoLCollection.Layout.overlapArea(_origRect, m, pad) > 0)
			{
				hasBlocker = true;
				if (mL < unionL) unionL = mL;
				if (mT < unionT) unionT = mT;
				if (mR > unionR) unionR = mR;
				if (mB > unionB) unionB = mB;
			}
		}

		if (hasBlocker)
		{
			addCand(_origRect.left, unionT - h - pad);
			addCand(_origRect.left, unionB + pad);
			addCand(unionR + pad, _origRect.top);
			addCand(unionL - w - pad, _origRect.top);
			addCand(unionR + pad, unionT);
			addCand(unionL - w - pad, unionT);
			addCand(unionR + pad, unionB - h);
			addCand(unionL - w - pad, unionB - h);
		}

		// Screen corner fallbacks so even dense clusters can find clean open space
		addCand(margin, 70);
		addCand(_viewW - w - margin, 70);
		addCand(margin, _viewH - h - 180);
		addCand(_viewW - w - margin, _viewH - h - 180);

		var best = null;
		var bestScore = Infinity;

		for (var c = 0; c < candidates.length; ++c)
		{
			var cand = candidates[c];
			var menuArea = totalArea(cand.left, cand.top);
			var anchorPenalty = 0;
			if (_anchorRect !== null && _anchorRect !== undefined)
			{
				anchorPenalty = QoLCollection.Layout.overlapArea(cand, _anchorRect, 2);
			}
			var dist = Math.abs(cand.left - _origRect.left) + Math.abs(cand.top - _origRect.top);
			var score = menuArea * 100000 + anchorPenalty * 1000 + dist;

			if (score < bestScore)
			{
				bestScore = score;
				best = cand;
			}
		}

		return best;
	},

	// Place a battlefield character/ability hover tooltip far to the left of the battlefield,
	// lower down and strictly clear of the combat log (collapsed or expanded), while avoiding
	// visible characters and ability menus whenever possible.
	findFarLeftTooltipPos: function( _tipW, _tipH, _anchorRect, _menuRects, _charRects, _viewW, _viewH, _combatLogRect )
	{
		var margin = 10;
		var menuPad = 8;
		var charPad = 6;
		var logPad = 10;
		var minX = margin;
		var maxX = Math.max(minX, _viewW - _tipW - margin);
		var globalMinY = margin;
		var maxY = Math.max(globalMinY, _viewH - _tipH - margin);

		var logRect = (_combatLogRect !== null && _combatLogRect !== undefined) ? _combatLogRect : null;
		var belowLogY = (logRect !== null) ? (logRect.top + logRect.height + logPad) : 65;
		var rightOfLogX = (logRect !== null) ? (logRect.left + logRect.width + logPad) : (minX + 360);

		// Prefer docking lower on the left side, always below the combat log when space permits
		var preferredTop = Math.min(maxY, Math.max(belowLogY, Math.round(_viewH * 0.45)));

		var menus = _menuRects || [];
		var chars = _charRects || [];

		var candidates = [];
		var addCand = function( _l, _t )
		{
			var r = { left: _l, top: _t, width: _tipW, height: _tipH };
			QoLCollection.Layout.clampRect(r, minX, globalMinY, _viewW - margin, _viewH - margin);
			candidates.push(r);
		};

		var addColumnSweep = function( _x, _yStart, _yEnd, _step )
		{
			var yStart = Math.max(globalMinY, Math.min(_yStart, maxY));
			var yEnd = Math.max(yStart, Math.min(_yEnd, maxY));
			addCand(_x, yStart);
			addCand(_x, yEnd);
			addCand(_x, (yStart + yEnd) / 2);
			for (var y = yStart; y <= yEnd; y += _step)
			{
				addCand(_x, y);
			}
		};

		// 1. Primary far-left column sweep strictly below the combat log
		var leftColStartY = Math.min(maxY, belowLogY);
		addColumnSweep(minX, leftColStartY, maxY, 24);
		addCand(minX, preferredTop);
		addCand(minX, maxY);

		// Snap cleanly above/below characters & menus that touch the far-left strip (staying below combat log)
		var i, r;
		for (i = 0; i < chars.length; ++i)
		{
			r = chars[i];
			if (r.left < minX + _tipW + charPad)
			{
				if (r.top - _tipH - charPad >= belowLogY)
					addCand(minX, r.top - _tipH - charPad);
				addCand(minX, Math.max(belowLogY, r.top + r.height + charPad));
			}
		}
		for (i = 0; i < menus.length; ++i)
		{
			r = menus[i];
			if (r.left < minX + _tipW + menuPad)
			{
				if (r.top - _tipH - menuPad >= belowLogY)
					addCand(minX, r.top - _tipH - menuPad);
				addCand(minX, Math.max(belowLogY, r.top + r.height + menuPad));
			}
		}

		// 2. Slightly shifted left-side columns below the combat log (if far-left edge is blocked)
		var maxInwardX = Math.min(maxX, 260);
		for (var ix = minX + 48; ix <= maxInwardX; ix += 48)
		{
			addColumnSweep(ix, leftColStartY, maxY, 48);
		}

		// 3. Column immediately to the right of the combat log (used if a very tall tooltip cannot fit below an expanded log)
		if (rightOfLogX <= maxX)
		{
			addColumnSweep(rightOfLogX, Math.min(maxY, 65), maxY, 36);
		}

		// 4. Far-right fallback column (only chosen if left side overlaps combat log / characters / menus)
		if (maxX > minX + 40)
		{
			addColumnSweep(maxX, Math.min(maxY, 65), maxY, 48);
		}

		var best = null;
		var bestScore = Infinity;

		for (var c = 0; c < candidates.length; ++c)
		{
			var cand = candidates[c];

			var logArea = (logRect !== null) ? QoLCollection.Layout.overlapArea(cand, logRect, logPad) : 0;

			var menuArea = 0;
			for (i = 0; i < menus.length; ++i)
				menuArea += QoLCollection.Layout.overlapArea(cand, menus[i], menuPad);

			var charArea = 0;
			for (i = 0; i < chars.length; ++i)
				charArea += QoLCollection.Layout.overlapArea(cand, chars[i], charPad);

			var anchorArea = 0;
			if (_anchorRect !== null && _anchorRect !== undefined)
				anchorArea = QoLCollection.Layout.overlapArea(cand, _anchorRect, 4);

			var xPenalty = Math.max(0, cand.left - minX) * 2.0;
			var yPenalty = Math.abs(cand.top - preferredTop) * 0.15;

			var score = logArea * 2000000 + menuArea * 1000000 + charArea * 10000 + anchorArea * 5000 + xPenalty + yPenalty;
			if (score < bestScore)
			{
				bestScore = score;
				best = cand;
			}
		}

		return best;
	}
};

QoLCollection.getCombatLogRect = function()
{
	var selectors = [
		'.tactical-screen .topbar-container .left-module-container',
		'.tactical-screen .topbar-event-log-module .l-event-logs-container',
		'.tactical-screen .topbar-event-log-module .ui-control.list'
	];

	var minL = Infinity;
	var minT = Infinity;
	var maxR = -Infinity;
	var maxB = -Infinity;
	var found = false;

	for (var i = 0; i < selectors.length; ++i)
	{
		var el = $(selectors[i]);
		if (el.length === 0 || !el.is(':visible'))
			continue;

		var off = el.offset();
		if (off === undefined || off === null)
			continue;

		var w = el.outerWidth(true);
		var h = el.outerHeight(true);
		if (w <= 0 || h <= 0)
			continue;

		found = true;
		if (off.left < minL) minL = off.left;
		if (off.top < minT) minT = off.top;
		if (off.left + w > maxR) maxR = off.left + w;
		if (off.top + h > maxB) maxB = off.top + h;
	}

	if (!found)
	{
		return {
			left: 0,
			top: 0,
			width: 360,
			height: 58
		};
	}

	return {
		left: minL,
		top: minT,
		width: maxR - minL,
		height: maxB - minT
	};
};

QoLCollection.repositionActiveTooltip = function()
{
	var tooltip = QoLCollection.getTooltipModule();
	if (tooltip === null || !tooltip.mIsVisible || tooltip.mContainer === null || tooltip.mContainer.hasClass('display-none'))
		return;

	if (typeof tooltip.QoL_avoidAbilityMenus === 'function')
	{
		tooltip.QoL_avoidAbilityMenus();
	}
};
