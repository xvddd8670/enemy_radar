version "4.8"

class enemy_radar_handler : StaticEventHandler {
    const max_level = 3;

    // позиции врагов на момент последнего обновления
    Array<double> enemy_x;
    Array<double> enemy_y;
    // номера линий карты, которые надо рисовать
    Array<int> wall_ids;
    // обновить списки сразу, не дожидаясь интервала
    bool need_update;

    clearscope static double get_option(String cvar_name) {
        return CVar.GetCVar(cvar_name, players[consoleplayer]).GetFloat();
    }

    // дальность зависит от купленного уровня
    clearscope static double get_range() {
        let pawn = players[consoleplayer].mo;
        return 750 + (pawn ? pawn.CountInv("radar_level") : 0) * 500;
    }

    // для цветов и целых настроек
    clearscope static int get_int(String cvar_name) {
        return CVar.GetCVar(cvar_name, players[consoleplayer]).GetInt();
    }

    // выбранный масштаб, но не больше купленного (-1 = максимальный)
    clearscope static double get_view_range() {
        int zoom = get_int("radar_zoom");
        double max_range = get_range();
        return zoom < 0 ? max_range : min(750 + zoom * 500, max_range);
    }

    clearscope static int get_price(int lvl) {
        return 150 + lvl * 100; // 150, 250, 350
    }

    // покупка меняет игру, поэтому идёт через сетевое событие
    override void NetworkProcess(ConsoleEvent e) {
        let pawn = players[e.player].mo;
        if (!pawn) return;

        // переключение по кругу между купленными дальностями
        if (e.name == "radar_zoom") {
            let zoom_cvar = CVar.GetCVar("radar_zoom", players[e.player]);
            int max_zoom = pawn.CountInv("radar_level");
            int zoom = zoom_cvar.GetInt();
            if (zoom < 0 || zoom > max_zoom) zoom = max_zoom;
            zoom = (zoom + 1) % (max_zoom + 1);
            zoom_cvar.SetInt(zoom == max_zoom ? -1 : zoom);

            need_update = true;
            return;
        }
        if (e.name != "radar_buy") return;

        int lvl = pawn.CountInv("radar_level");
        int price = get_price(lvl);
        if (lvl >= max_level || pawn.CountInv("WeaponParts") < price) return;

        pawn.TakeInventory("WeaponParts", price);
        pawn.GiveInventory("radar_level", 1);
    }

    override void WorldLoaded(WorldEvent e) {
        enemy_x.Clear();
        enemy_y.Clear();
        wall_ids.Clear();
    }

    // есть ли у линии пол примерно на высоте игрока
    bool is_near_height(Line wall, double z, double max_height) {
        if (abs(wall.frontsector.floorplane.ZatPoint(wall.v1.p) - z) <= max_height) return true;
        return wall.backsector && abs(wall.backsector.floorplane.ZatPoint(wall.v1.p) - z) <= max_height;
    }

    // стена, уступ, дверь или преграда (обычные границы секторов не нужны)
    bool is_wall(Line wall) {
        if (!wall.backsector || (wall.flags & (Line.ML_BLOCKING | Line.ML_SECRET))) return true;
        Vector2 pos = wall.v1.p;
        double front_floor = wall.frontsector.floorplane.ZatPoint(pos);
        double back_floor = wall.backsector.floorplane.ZatPoint(pos);
        double gap = min(wall.frontsector.ceilingplane.ZatPoint(pos), wall.backsector.ceilingplane.ZatPoint(pos))
                     - max(front_floor, back_floor);
        return abs(front_floor - back_floor) > 24 || gap < 56;
    }

    void collect_walls(Actor pawn, double reach) {
        wall_ids.Clear();
        if (get_option("radar_map") == 0) return;
        double max_height = get_option("radar_max_height");

        for (int i = 0; i < level.lines.Size(); i++) {
            Line wall = level.lines[i];
            // только разведанные и не скрытые
            if (!(wall.flags & Line.ML_MAPPED) || (wall.flags & Line.ML_DONTDRAW)) continue;

            Vector2 a = wall.v1.p;
            Vector2 b = wall.v2.p;
            if (min(a.x, b.x) > pawn.pos.x + reach || max(a.x, b.x) < pawn.pos.x - reach) continue;
            if (min(a.y, b.y) > pawn.pos.y + reach || max(a.y, b.y) < pawn.pos.y - reach) continue;

            if (is_wall(wall) && is_near_height(wall, pawn.pos.z, max_height)) wall_ids.Push(i);
        }
    }

    override void WorldTick() {
        int interval = max(1, int(get_option("radar_interval")));
        if (level.maptime % interval != 0 && !need_update) return;
        need_update = false;

        enemy_x.Clear();
        enemy_y.Clear();
        let pawn = players[consoleplayer].mo;
        if (!pawn) return;

        double radar_range = get_view_range();
        collect_walls(pawn, radar_range * 1.5);
        double max_height = get_option("radar_max_height");
        // 1.5 - чтобы захватить углы повёрнутого квадрата
        let it = BlockThingsIterator.Create(pawn, radar_range * 1.5);
        while (it.Next()) {
            let mo = it.thing;
            if (mo && mo.bIsMonster && mo.bShootable && !mo.bCorpse && mo.health > 0 && !mo.bFriendly && !mo.bDormant
                && abs(mo.pos.z - pawn.pos.z) <= max_height) {
                enemy_x.Push(mo.pos.x);
                enemy_y.Push(mo.pos.y);
            }
        }
    }

    // пунктирное кольцо из точек 2x2
    ui void draw_ring(int center_x, int center_y, double ring_radius, double alpha) {
        int dots = max(24, int(ring_radius * 1.5));
        for (int i = 0; i < dots; i++) {
            double angle = 360.0 * i / dots;
            Screen.Dim("White", alpha, center_x + int(round(cos(angle) * ring_radius)) - 1,
                       center_y + int(round(sin(angle) * ring_radius)) - 1, 2, 2);
        }
    }

    // сужает видимую часть отрезка [t0, t1] по одной оси квадрата
    ui double, double clip_axis(double start, double delta, double size, double t0, double t1) {
        if (delta == 0) {
            if (abs(start) > size) return 1, 0;
            return t0, t1;
        }
        double first = (-size - start) / delta;
        double second = (size - start) / delta;
        return max(t0, min(first, second)), min(t1, max(first, second));
    }

    // обрезает отрезок по кругу или квадрату радара
    ui bool, Vector2, Vector2 clip_line(Vector2 a, Vector2 b, double size, bool is_circle) {
        Vector2 d = b - a;
        double t0 = 0;
        double t1 = 1;
        if (is_circle) {
            double qa = d.x * d.x + d.y * d.y;
            double qb = 2 * (a.x * d.x + a.y * d.y);
            double disc = qb * qb - 4 * qa * (a.x * a.x + a.y * a.y - size * size);
            if (qa == 0 || disc <= 0) return false, a, b;
            t0 = max(t0, (-qb - sqrt(disc)) / (2 * qa));
            t1 = min(t1, (-qb + sqrt(disc)) / (2 * qa));
        } else {
            [t0, t1] = clip_axis(a.x, d.x, size, t0, t1);
            [t0, t1] = clip_axis(a.y, d.y, size, t0, t1);
        }
        return t0 < t1, a + d * t0, a + d * t1;
    }

    // мировые координаты -> (вправо, вперёд) относительно взгляда
    ui Vector2 to_radar(Vector2 pos, Vector3 view_pos, double angle) {
        double dx = pos.x - view_pos.x;
        double dy = pos.y - view_pos.y;
        return (dx * sin(angle) - dy * cos(angle), dx * cos(angle) + dy * sin(angle));
    }

    override void RenderOverlay(RenderEvent e) {
        if (gamestate != GS_LEVEL || automapactive) return;

        bool is_circle = get_option("radar_shape") == 1;
        double opacity = get_option("radar_opacity");
        int corner = int(get_option("radar_corner"));
        int radius = int(Screen.GetHeight() * get_option("radar_size") / 100);
        int offset_x = int(get_option("radar_offset_x"));
        int offset_y = int(get_option("radar_offset_y"));

        // нечётный угол - правый, 2 и 3 - нижние
        int center_x = (corner % 2 == 1) ? Screen.GetWidth() - radius - offset_x : radius + offset_x;
        int center_y = (corner >= 2) ? Screen.GetHeight() - radius - offset_y : radius + offset_y;

        // фон: круг собираем из горизонтальных полосок
        if (is_circle) {
            for (int row = -radius; row < radius; row += 2) {
                int half = int(sqrt(double(radius * radius - row * row)));
                Screen.Dim("Black", opacity * 0.6, center_x - half, center_y + row, half * 2, 2);
            }
        } else {
            Screen.Dim("Black", opacity * 0.6, center_x - radius, center_y - radius, radius * 2, radius * 2);
        }
        double radar_range = get_view_range();
        double a = e.ViewAngle;

        // кольца расстояний каждые 500 единиц
        bool show_rings = get_int("radar_rings") != 0;
        for (int ring_dist = 500; show_rings && ring_dist < radar_range; ring_dist += 500) {
            double ring_radius = radius * ring_dist / radar_range;
            draw_ring(center_x, center_y, ring_radius, opacity * 0.15);
        }

        // стены поверх колец
        double map_scale = radius / radar_range;
        int map_alpha = int(255 * opacity * get_option("radar_map_opacity"));
        Color wall_color = get_int("radar_wall_color");
        for (int i = 0; i < wall_ids.Size(); i++) {
            Line wall = level.lines[wall_ids[i]];
            bool visible;
            Vector2 line_start;
            Vector2 line_end;
            [visible, line_start, line_end] = clip_line(to_radar(wall.v1.p, e.ViewPos, a),
                                                        to_radar(wall.v2.p, e.ViewPos, a), radar_range, is_circle);
            if (!visible) continue;

            Screen.DrawThickLine(center_x + int(line_start.x * map_scale), center_y - int(line_start.y * map_scale),
                                 center_x + int(line_end.x * map_scale), center_y - int(line_end.y * map_scale),
                                 2, wall_color, map_alpha);
        }
        int player_size = get_int("radar_player_size");
        Color player_color = get_int("radar_player_color");
        Screen.Dim(player_color, opacity, center_x - player_size / 2, center_y - player_size / 2,
                   player_size, player_size);

        int enemy_size = get_int("radar_enemy_size");
        Color enemy_color = get_int("radar_enemy_color");

        for (int i = 0; i < enemy_x.Size(); i++) {
            double dx = enemy_x[i] - e.ViewPos.x;
            double dy = enemy_y[i] - e.ViewPos.y;
            double right = dx * sin(a) - dy * cos(a);
            double forward = dx * cos(a) + dy * sin(a);

            double dist = is_circle ? sqrt(right * right + forward * forward)
                                    : max(abs(right), abs(forward));
            if (dist > radar_range) continue;

            int x = center_x + int(right / radar_range * radius);
            int y = center_y - int(forward / radar_range * radius);
            Screen.Dim(enemy_color, opacity, x - enemy_size / 2, y - enemy_size / 2, enemy_size, enemy_size);
        }
    }
}

class radar_level : Inventory {
    Default {
        Inventory.MaxAmount 3;
        Inventory.InterHubAmount 3; // не урезать при смене уровня
        +INVENTORY.UNDROPPABLE
    }
}

class radar_shop_menu : GenericMenu {
    void draw_line(String text, int color_id, int x, int y, double text_scale) {
        Screen.DrawText(SmallFont, color_id, x, y, text, DTA_ScaleX, text_scale, DTA_ScaleY, text_scale);
    }

    override void Drawer() {
        let pawn = players[consoleplayer].mo;
        if (!pawn) return;

        int lvl = pawn.CountInv("radar_level");
        int parts = pawn.CountInv("WeaponParts");
        int line = Screen.GetHeight() / 25; // высота строки
        double text_scale = line * 0.8 / SmallFont.GetHeight();
        int x = Screen.GetWidth() / 2 - line * 7;
        int y = Screen.GetHeight() / 2 - line * 3;

        Screen.Dim("Black", 0.85, x - line, y - line, line * 16, line * 8);
        draw_line("RADAR UPGRADES", Font.CR_GOLD, x, y, text_scale);
        draw_line(String.Format("Weapon parts: %d", parts), Font.CR_WHITE, x, y + line, text_scale);
        draw_line(String.Format("Level: %d / 3    Range: %d", lvl, int(enemy_radar_handler.get_range())),
                  Font.CR_WHITE, x, y + line * 2, text_scale);

        if (lvl >= enemy_radar_handler.max_level) {
            draw_line("Max level", Font.CR_GREEN, x, y + line * 4, text_scale);
        } else {
            int price = enemy_radar_handler.get_price(lvl);
            draw_line(String.Format("[Enter] Buy +500 range: %d parts", price),
                      parts >= price ? Font.CR_GREEN : Font.CR_RED, x, y + line * 4, text_scale);
        }
        draw_line("[Esc] Close", Font.CR_GRAY, x, y + line * 5, text_scale);
    }

    override bool MenuEvent(int mkey, bool fromcontroller) {
        if (mkey == MKEY_Enter) {
            EventHandler.SendNetworkEvent("radar_buy");
            return true;
        }
        return Super.MenuEvent(mkey, fromcontroller);
    }
}
