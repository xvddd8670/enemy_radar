version "4.8"

class enemy_radar_handler : StaticEventHandler {
    const max_level = 3;

    // позиции врагов на момент последнего обновления
    Array<double> enemy_x;
    Array<double> enemy_y;

    clearscope static double get_option(String cvar_name) {
        return CVar.GetCVar(cvar_name, players[consoleplayer]).GetFloat();
    }

    // дальность зависит от купленного уровня
    clearscope static double get_range() {
        let pawn = players[consoleplayer].mo;
        return 750 + (pawn ? pawn.CountInv("radar_level") : 0) * 500;
    }

    clearscope static int get_price(int lvl) {
        return 150 + lvl * 100; // 150, 250, 350
    }

    // покупка меняет игру, поэтому идёт через сетевое событие
    override void NetworkProcess(ConsoleEvent e) {
        if (e.name != "radar_buy") return;
        let pawn = players[e.player].mo;
        if (!pawn) return;

        int lvl = pawn.CountInv("radar_level");
        int price = get_price(lvl);
        if (lvl >= max_level || pawn.CountInv("WeaponParts") < price) return;

        pawn.TakeInventory("WeaponParts", price);
        pawn.GiveInventory("radar_level", 1);
    }

    override void WorldLoaded(WorldEvent e) {
        enemy_x.Clear();
        enemy_y.Clear();
    }

    override void WorldTick() {
        int interval = max(1, int(get_option("radar_interval")));
        if (level.maptime % interval != 0) return;

        enemy_x.Clear();
        enemy_y.Clear();
        let pawn = players[consoleplayer].mo;
        if (!pawn) return;

        double radar_range = get_range();
        // 1.5 - чтобы захватить углы повёрнутого квадрата
        let it = BlockThingsIterator.Create(pawn, radar_range * 1.5);
        while (it.Next()) {
            let mo = it.thing;
            if (mo && mo.bIsMonster && mo.health > 0 && !mo.bFriendly && !mo.bDormant) {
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
        Screen.Dim("Green", opacity, center_x - 3, center_y - 3, 6, 6);

        double radar_range = get_range();
        double a = e.ViewAngle;

        // кольца расстояний каждые 500 единиц
        for (int ring_dist = 500; ring_dist < radar_range; ring_dist += 500) {
            double ring_radius = radius * ring_dist / radar_range;
            draw_ring(center_x, center_y, ring_radius, opacity * 0.15);
        }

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
            Screen.Dim("Red", opacity, x - 3, y - 3, 6, 6);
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
