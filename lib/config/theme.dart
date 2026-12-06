// lib/config/theme.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ============================================================
  // EXACT PALETTE SPECIFICATION
  // ============================================================

  static const Color primaryDarkTeal = Color(0xFF005B55); // #005B55 Primary Dark Teal
  static const Color secondaryTeal = Color(0xFF087F75);   // #087F75 Secondary Teal
  static const Color accentGold = Color(0xFFBCEAD5);      // #BCEAD5 Soft Mint Teal (Sidebar Active Color)

  // Soft Pastel Card Backgrounds
  static const Color kpiCustomerBlue = Color(0xFFEAF2FF);       // #EAF2FF
  static const Color kpiGoldCream = Color(0xFFFFF6DA);          // #FFF6DA
  static const Color kpiLoanMint = Color(0xFFE4FAEF);           // #E4FAEF
  static const Color kpiOutstandingPink = Color(0xFFFCE9EF);    // #FCE9EF
  static const Color kpiCollectionLavender = Color(0xFFF3ECFF); // #F3ECFF
  static const Color kpiPartialCyan = Color(0xFFE5F8FC);        // #E5F8FC
  static const Color kpiTodayGreen = Color(0xFFEDFAE8);         // #EDFAE8
  static const Color kpiClosedRose = Color(0xFFFCEAEA);         // #FCEAEA
  static const Color kpiReleasePurple = Color(0xFFF1EBFF);       // #F1EBFF

  static const Color sidebarBackground = Color(0xFF005B55); // #005B55 Dark Teal
  static const Color topbarBackground = Color(0xFF005B55);  // #005B55 Dark Teal
  static const Color sidebarActiveMint = Color(0xFFBCEAD5); // #BCEAD5 Soft Mint Teal Active Button
  static const Color sidebarActiveGold = Color(0xFFBCEAD5); // #BCEAD5 Active Button Color
  static const Color mainText = Color(0xFF151B23);          // #151B23
  static const Color secondaryText = Color(0xFF64748B);     // #64748B
  static const Color borderLight = Color(0xFFE3E8EC);        // #E3E8EC
  static const Color mainBackground = Color(0xFFFFFFFF);    // #FFFFFF

  // Backward Compatibility Aliases - Mapped to Sidebar Active Soft Mint Teal (#BCEAD5)
  static const Color goldPrimary = Color(0xFFBCEAD5); // #BCEAD5 Soft Mint Teal
  static const Color goldDark = Color(0xFF087F75);    // #087F75 Secondary Dark Teal
  static const Color goldLight = Color(0xFFE4FAEF);   // #E4FAEF Light Mint
  static const Color goldAccent = Color(0xFFBCEAD5);  // #BCEAD5 Soft Mint Teal

  static const Color primaryText = Color(0xFF151B23);
  static const Color accentDarkTeal = Color(0xFF005B55);
  static const Color lightGreyBorder = Color(0xFFE3E8EC);
  static const Color mutedBg = Color(0xFFF8FAFC);

  static const Color silverPrimary = Color(0xFF64748B);
  static const Color silverLight = Color(0xFFF1F5F9);
  static const Color silverDark = Color(0xFF64748B);
  static const Color silverBorder = Color(0xFFE3E8EC);

  static const Color darkNavy = Color(0xFF005B55);
  static const Color darkNavyLight = Color(0xFF087F75);
  static const Color darkCharcoal = Color(0xFF151B23);

  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceWhite = Color(0xFFFFFFFF);

  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFBCEAD5), Color(0xFF8CE3C3)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkNavyGradient = LinearGradient(
    colors: [Color(0xFF57707A), Color(0xFF245B64)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Status Badges
  static const Color statusActive = Color(0xFF059669);
  static const Color statusClosed = Color(0xFF7B919C);
  static const Color statusPending = Color(0xFFD97706);
  static const Color statusDanger = Color(0xFFE11D48);
  static const Color statusInfo = Color(0xFF2563EB);

  // Card Decoration Helper
  static BoxDecoration cardDecoration({
    Color backgroundColor = Colors.white,
    Color borderColor = lightGreyBorder,
    double borderRadius = 14.0,
    bool hasShadow = true,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderColor, width: 1.0),
      boxShadow: hasShadow
          ? const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ]
          : null,
    );
  }

  // ============================================================
  // GLOBAL LIGHT THEME
  // ============================================================

  static ThemeData get lightTheme {
    final baseTextTheme =
        GoogleFonts.plusJakartaSansTextTheme();

    return ThemeData(
      useMaterial3: true,

      brightness:
          Brightness.light,

      // ========================================================
      // COLORS
      // ========================================================

      primaryColor:
          goldPrimary,

      scaffoldBackgroundColor:
          backgroundLight,

      colorScheme:
          const ColorScheme.light(
        primary:
            goldPrimary,

        onPrimary:
            darkNavy,

        secondary:
            silverDark,

        onSecondary:
            Colors.white,

        surface:
            surfaceWhite,

        onSurface:
            darkNavy,

        surfaceContainerHighest:
            silverLight,

        outline:
            silverBorder,

        error:
            statusDanger,

        onError:
            Colors.white,
      ),

      // ========================================================
      // APP BAR
      // ========================================================

      appBarTheme:
          AppBarTheme(
        backgroundColor:
            darkNavy,

        foregroundColor:
            Colors.white,

        elevation:
            0,

        scrolledUnderElevation:
            0,

        centerTitle:
            false,

        titleTextStyle:
            GoogleFonts.plusJakartaSans(
          fontSize:
              18,

          fontWeight:
              FontWeight.w700,

          color:
              Colors.white,
        ),

        iconTheme:
            const IconThemeData(
          color:
              goldPrimary,
        ),

        actionsIconTheme:
            const IconThemeData(
          color:
              Colors.white,
        ),
      ),

      // ========================================================
      // CARD
      // ========================================================

      cardTheme:
          CardThemeData(
        color:
            surfaceWhite,

        elevation:
            1,

        shadowColor:
            Colors.black.withValues(alpha: 
          0.05,
        ),

        margin:
            EdgeInsets.zero,

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            12,
          ),

          side:
              const BorderSide(
            color:
                silverBorder,

            width:
                0.8,
          ),
        ),
      ),

      // ========================================================
      // ELEVATED BUTTON
      // ========================================================

      elevatedButtonTheme:
          ElevatedButtonThemeData(
        style:
            ElevatedButton.styleFrom(
          backgroundColor:
              goldPrimary,

          foregroundColor:
              darkNavy,

          disabledBackgroundColor:
              silverLight,

          disabledForegroundColor:
              silverDark,

          elevation:
              1,

          minimumSize:
              const Size(
            0,
            42,
          ),

          padding:
              const EdgeInsets.symmetric(
            horizontal:
                16,

            vertical:
                10,
          ),

          shape:
              RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(
              8,
            ),
          ),

          textStyle:
              GoogleFonts.plusJakartaSans(
            fontSize:
                13,

            fontWeight:
                FontWeight.w700,

            letterSpacing:
                0.3,
          ),
        ),
      ),

      // ========================================================
      // OUTLINED BUTTON
      // ========================================================

      outlinedButtonTheme:
          OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
          foregroundColor:
              darkNavy,

          side:
              const BorderSide(
            color:
                silverBorder,

            width:
                1.2,
          ),

          minimumSize:
              const Size(
            0,
            42,
          ),

          padding:
              const EdgeInsets.symmetric(
            horizontal:
                16,

            vertical:
                10,
          ),

          shape:
              RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(
              8,
            ),
          ),

          textStyle:
              GoogleFonts.plusJakartaSans(
            fontSize:
                13,

            fontWeight:
                FontWeight.w600,
          ),
        ),
      ),

      // ========================================================
      // TEXT BUTTON
      // ========================================================

      textButtonTheme:
          TextButtonThemeData(
        style:
            TextButton.styleFrom(
          foregroundColor:
              goldDark,

          minimumSize:
              const Size(
            0,
            40,
          ),

          padding:
              const EdgeInsets.symmetric(
            horizontal:
                10,

            vertical:
                8,
          ),

          textStyle:
              GoogleFonts.plusJakartaSans(
            fontSize:
                12,

            fontWeight:
                FontWeight.w700,
          ),
        ),
      ),

      // ========================================================
      // INPUT FIELDS
      // ========================================================

      inputDecorationTheme:
          InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 8,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: silverBorder,
          ),
        ),

        enabledBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),

          borderSide:
              const BorderSide(
            color:
                silverBorder,
          ),
        ),

        focusedBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),

          borderSide:
              const BorderSide(
            color:
                goldPrimary,

            width:
                1.8,
          ),
        ),

        errorBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),

          borderSide:
              const BorderSide(
            color:
                statusDanger,
          ),
        ),

        focusedErrorBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),

          borderSide:
              const BorderSide(
            color:
                statusDanger,

            width:
                1.8,
          ),
        ),

        labelStyle:
            const TextStyle(
          color:
              silverDark,

          fontSize:
              13,
        ),

        floatingLabelStyle:
            const TextStyle(
          color:
              goldDark,

          fontSize:
              13,

          fontWeight:
              FontWeight.w600,
        ),

        hintStyle:
            TextStyle(
          color:
              silverDark.withValues(alpha: 
            0.7,
          ),

          fontSize:
              13,
        ),

        prefixIconColor:
            silverDark,

        suffixIconColor:
            silverDark,

        errorStyle:
            const TextStyle(
          color:
              statusDanger,

          fontSize:
              11,

          fontWeight:
              FontWeight.w600,
        ),
      ),

      // ========================================================
      // DROPDOWN
      // ========================================================

      dropdownMenuTheme:
          DropdownMenuThemeData(
        textStyle:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontSize:
              13,
        ),

        inputDecorationTheme:
            InputDecorationTheme(
          filled:
              true,

          fillColor:
              Colors.white,

          border:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              8,
            ),

            borderSide:
                const BorderSide(
              color:
                  silverBorder,
            ),
          ),

          enabledBorder:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              8,
            ),

            borderSide:
                const BorderSide(
              color:
                  silverBorder,
            ),
          ),

          focusedBorder:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              8,
            ),

            borderSide:
                const BorderSide(
              color:
                  goldPrimary,

              width:
                  1.8,
            ),
          ),
        ),
      ),

      // ========================================================
      // DATA TABLE
      // ========================================================

      dataTableTheme:
          DataTableThemeData(
        headingRowColor:
            WidgetStateProperty.all(
          silverLight,
        ),

        dataRowColor:
            WidgetStateProperty.all(
          Colors.white,
        ),

        headingTextStyle:
            GoogleFonts.plusJakartaSans(
          fontSize:
              12,

          fontWeight:
              FontWeight.w800,

          color:
              darkNavy,
        ),

        dataTextStyle:
            GoogleFonts.plusJakartaSans(
          fontSize:
              12,

          color:
              darkNavy,
        ),

        dividerThickness:
            0.6,

        horizontalMargin:
            14,

        columnSpacing:
            22,
      ),

      // ========================================================
      // LIST TILE
      // ========================================================

      listTileTheme:
          ListTileThemeData(
        tileColor:
            Colors.white,

        iconColor:
            goldDark,

        textColor:
            darkNavy,

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),
        ),

        contentPadding:
            const EdgeInsets.symmetric(
          horizontal:
              12,

          vertical:
              4,
        ),

        dense:
            false,
      ),

      // ========================================================
      // DIALOG
      // ========================================================

      dialogTheme:
          DialogThemeData(
        backgroundColor:
            Colors.white,

        surfaceTintColor:
            Colors.transparent,

        elevation:
            8,

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
        ),

        titleTextStyle:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontSize:
              18,

          fontWeight:
              FontWeight.w800,
        ),

        contentTextStyle:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavyLight,

          fontSize:
              13,
        ),
      ),

      // ========================================================
      // BOTTOM NAVIGATION
      // ========================================================

      bottomNavigationBarTheme:
          BottomNavigationBarThemeData(
        backgroundColor:
            darkNavy,

        selectedItemColor:
            goldPrimary,

        unselectedItemColor:
            silverDark,

        type:
            BottomNavigationBarType.fixed,

        elevation:
            8,

        selectedLabelStyle:
            GoogleFonts.plusJakartaSans(
          fontWeight:
              FontWeight.w600,

          fontSize:
              11,
        ),

        unselectedLabelStyle:
            GoogleFonts.plusJakartaSans(
          fontSize:
              10,
        ),
      ),

      // ========================================================
      // SNACKBAR
      // ========================================================

      snackBarTheme:
          SnackBarThemeData(
        backgroundColor:
            darkNavy,

        contentTextStyle:
            GoogleFonts.plusJakartaSans(
          color:
              Colors.white,

          fontSize:
              12,

          fontWeight:
              FontWeight.w600,
        ),

        behavior:
            SnackBarBehavior.floating,

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            8,
          ),
        ),
      ),

      // ========================================================
      // PROGRESS INDICATOR
      // ========================================================

      progressIndicatorTheme:
          const ProgressIndicatorThemeData(
        color:
            goldPrimary,

        linearTrackColor:
            silverLight,

        circularTrackColor:
            Colors.transparent,
      ),

      // ========================================================
      // CHECKBOX
      // ========================================================

      checkboxTheme:
          CheckboxThemeData(
        fillColor:
            WidgetStateProperty
                .resolveWith(
          (states) {
            if (states.contains(
              WidgetState.selected,
            )) {
              return goldPrimary;
            }

            return Colors.white;
          },
        ),

        checkColor:
            WidgetStateProperty.all(
          darkNavy,
        ),

        side:
            const BorderSide(
          color:
              silverBorder,

          width:
              1.2,
        ),

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            4,
          ),
        ),
      ),

      // ========================================================
      // SWITCH
      // ========================================================

      switchTheme:
          SwitchThemeData(
        thumbColor:
            WidgetStateProperty
                .resolveWith(
          (states) {
            if (states.contains(
              WidgetState.selected,
            )) {
              return goldPrimary;
            }

            return silverDark;
          },
        ),

        trackColor:
            WidgetStateProperty
                .resolveWith(
          (states) {
            if (states.contains(
              WidgetState.selected,
            )) {
              return goldLight;
            }

            return silverLight;
          },
        ),
      ),

      // ========================================================
      // DIVIDER
      // ========================================================

      dividerTheme:
          const DividerThemeData(
        color:
            silverBorder,

        thickness:
            0.7,

        space:
            1,
      ),

      // ========================================================
      // TYPOGRAPHY
      // ========================================================

      textTheme:
          baseTextTheme.copyWith(
        displayLarge:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.bold,
        ),

        displayMedium:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.bold,
        ),

        headlineLarge:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w800,
        ),

        headlineMedium:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w700,
        ),

        headlineSmall:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w700,
        ),

        titleLarge:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w700,

          fontSize:
              18,
        ),

        titleMedium:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w600,

          fontSize:
              15,
        ),

        titleSmall:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w600,

          fontSize:
              13,
        ),

        bodyLarge:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontSize:
              14,
        ),

        bodyMedium:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavyLight,

          fontSize:
              13,
        ),

        bodySmall:
            GoogleFonts.plusJakartaSans(
          color:
              silverDark,

          fontSize:
              11,
        ),

        labelLarge:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w700,

          fontSize:
              13,
        ),

        labelMedium:
            GoogleFonts.plusJakartaSans(
          color:
              darkNavy,

          fontWeight:
              FontWeight.w600,

          fontSize:
              11,
        ),
      ),
    );
  }

  // ============================================================
  // SILVER GRADIENT
  // ============================================================

  static const LinearGradient silverGradient =
      LinearGradient(
    colors: [
      Color(0xFFFFFFFF),
      Color(0xFFF1F5F9),
      Color(0xFFE2E8F0),
    ],

    begin:
        Alignment.topLeft,

    end:
        Alignment.bottomRight,
  );
}